CLASS zcl_s4d401_buffer_bench DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    TYPES ty_variant TYPE c LENGTH 10.
    TYPES ty_row TYPE zcl_s4d401_flight_buffer=>ty_row.
    TYPES ty_rows TYPE zcl_s4d401_flight_buffer=>ty_rows.
    TYPES ty_ids TYPE STANDARD TABLE OF zcl_s4d401_flight_buffer=>ty_request_id WITH EMPTY KEY.
    TYPES ty_carriers TYPE STANDARD TABLE OF zcl_s4d401_flight_buffer=>ty_carrier WITH EMPTY KEY.
    TYPES ty_airports TYPE STANDARD TABLE OF zcl_s4d401_flight_buffer=>ty_airport WITH EMPTY KEY.
    TYPES ty_sorted TYPE SORTED TABLE OF ty_row WITH UNIQUE KEY request_id.
    TYPES ty_hash_carrier TYPE HASHED TABLE OF ty_row WITH UNIQUE KEY request_id
      WITH NON-UNIQUE SORTED KEY by_carrier COMPONENTS carrier_id request_id.

    CONSTANTS reload_carrier TYPE zcl_s4d401_flight_buffer=>ty_carrier VALUE 'C00'.
    CONSTANTS first_airport TYPE zcl_s4d401_flight_buffer=>ty_airport VALUE 'Z00'.
    CONSTANTS benchmark_size TYPE i VALUE 10000.  " 0 misst beide Datenmengen
    CONSTANTS variant_filter TYPE ty_variant VALUE 'STANDARD'.  " Leer misst alle Varianten

    TYPES:
      BEGIN OF ty_workload,
        ids          TYPE ty_ids,
        carriers     TYPE ty_carriers,
        airports     TYPE ty_airports,
        replacements TYPE ty_rows,
      END OF ty_workload,
      BEGIN OF ty_check,
        id_hits          TYPE i,
        id_quantity      TYPE decfloat34,
        carrier_hits     TYPE i,
        destination_hits TYPE i,
        rows_after       TYPE i,
        updated_quantity TYPE decfloat34,
      END OF ty_check,
      BEGIN OF ty_metrics,
        build_us       TYPE int8,
        id_us          TYPE int8,
        carrier_us     TYPE int8,
        destination_us TYPE int8,
        refresh_us     TYPE int8,
        check          TYPE ty_check,
      END OF ty_metrics,
      BEGIN OF ty_sample,
        data_rows TYPE i,
        repetition TYPE i,
        variant TYPE ty_variant,
        metrics TYPE ty_metrics,
      END OF ty_sample,
      ty_samples TYPE STANDARD TABLE OF ty_sample WITH EMPTY KEY.

    CLASS-METHODS make_rows
      IMPORTING iv_size TYPE i
      RETURNING VALUE(rt_rows) TYPE ty_rows.
    CLASS-METHODS make_workload
      IMPORTING it_rows TYPE ty_rows
      RETURNING VALUE(rs_workload) TYPE ty_workload.
    CLASS-METHODS elapsed_us
      IMPORTING iv_start TYPE utclong
      RETURNING VALUE(rv_us) TYPE int8.
    CLASS-METHODS measure_standard
      IMPORTING
        it_seed     TYPE ty_rows
        is_workload TYPE ty_workload
      RETURNING VALUE(rs_metrics) TYPE ty_metrics.
    CLASS-METHODS measure_sorted
      IMPORTING
        it_seed     TYPE ty_rows
        is_workload TYPE ty_workload
      RETURNING VALUE(rs_metrics) TYPE ty_metrics.
    CLASS-METHODS measure_hash
      IMPORTING
        it_seed     TYPE ty_rows
        is_workload TYPE ty_workload
      RETURNING VALUE(rs_metrics) TYPE ty_metrics.
    CLASS-METHODS measure_hash_plus
      IMPORTING
        it_seed     TYPE ty_rows
        is_workload TYPE ty_workload
      RETURNING VALUE(rs_metrics) TYPE ty_metrics.
ENDCLASS.

CLASS zcl_s4d401_buffer_bench IMPLEMENTATION.
  METHOD make_rows.
    DO iv_size TIMES.
      DATA(number) = ( ( sy-index - 1 ) * 7919 ) MOD iv_size + 1.
      DATA(carrier_nr) = ( number - 1 ) MOD 20.
      DATA(airport_nr) = ( ( number - 1 ) DIV 20 ) MOD 10.
      APPEND VALUE #(
        request_id    = |B-{ number WIDTH = 6 ALIGN = RIGHT PAD = '0' }|
        carrier_id    = |C{ carrier_nr WIDTH = 2 ALIGN = RIGHT PAD = '0' }|
        airport_to    = |Z{ airport_nr WIDTH = 2 ALIGN = RIGHT PAD = '0' }|
        airport_from  = 'HAM'
        service_level = 'STANDARD'
        quantity      = ( number MOD 37 ) + 1
        unit_price    = 10
        currency      = 'EUR' ) TO rt_rows.
    ENDDO.
  ENDMETHOD.

  METHOD make_workload.
    DATA(size) = lines( it_rows ).
    DO 240 TIMES.
      DATA(index) = ( sy-index * 3571 ) MOD size + 1.
      APPEND it_rows[ index ]-request_id TO rs_workload-ids.
    ENDDO.
    DO 30 TIMES.
      DATA(carrier_nr) = ( sy-index - 1 ) MOD 20.
      DATA(airport_nr) = ( sy-index - 1 ) MOD 10.
      APPEND |C{ carrier_nr WIDTH = 2 ALIGN = RIGHT PAD = '0' }| TO rs_workload-carriers.
      APPEND |Z{ airport_nr WIDTH = 2 ALIGN = RIGHT PAD = '0' }| TO rs_workload-airports.
    ENDDO.
    LOOP AT it_rows INTO DATA(row) WHERE carrier_id = reload_carrier.
      row-quantity += 1.
      APPEND row TO rs_workload-replacements.
    ENDLOOP.
  ENDMETHOD.

  METHOD elapsed_us.
    rv_us = CONV int8( utclong_diff( high = utclong_current( ) low = iv_start ) * 1000000 ).
  ENDMETHOD.

  METHOD measure_standard.
    DATA work TYPE ty_rows.
    FIELD-SYMBOLS <row> TYPE ty_row.

    DATA(started) = utclong_current( ).
    INSERT LINES OF it_seed INTO TABLE work.
    rs_metrics-build_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-ids INTO DATA(id).
      READ TABLE work ASSIGNING <row> WITH KEY request_id = id.
      IF sy-subrc = 0.
        rs_metrics-check-id_hits += 1.
        rs_metrics-check-id_quantity += <row>-quantity.
      ENDIF.
    ENDLOOP.
    rs_metrics-id_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-carriers INTO DATA(carrier).
      LOOP AT work ASSIGNING <row> WHERE carrier_id = carrier.
        rs_metrics-check-carrier_hits += 1.
      ENDLOOP.
    ENDLOOP.
    rs_metrics-carrier_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-airports INTO DATA(airport).
      LOOP AT work ASSIGNING <row> WHERE airport_to = airport.
        rs_metrics-check-destination_hits += 1.
      ENDLOOP.
    ENDLOOP.
    rs_metrics-destination_us = elapsed_us( started ).

    started = utclong_current( ).
    DELETE work WHERE carrier_id = reload_carrier.
    INSERT LINES OF is_workload-replacements INTO TABLE work.
    rs_metrics-refresh_us = elapsed_us( started ).

    rs_metrics-check-rows_after = lines( work ).
    LOOP AT work ASSIGNING <row> WHERE carrier_id = reload_carrier.
      rs_metrics-check-updated_quantity += <row>-quantity.
    ENDLOOP.
  ENDMETHOD.

  METHOD measure_sorted.
    DATA work TYPE ty_sorted.
    FIELD-SYMBOLS <row> TYPE ty_row.

    DATA(started) = utclong_current( ).
    INSERT LINES OF it_seed INTO TABLE work.
    rs_metrics-build_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-ids INTO DATA(id).
      READ TABLE work ASSIGNING <row> WITH TABLE KEY request_id = id.
      IF sy-subrc = 0.
        rs_metrics-check-id_hits += 1.
        rs_metrics-check-id_quantity += <row>-quantity.
      ENDIF.
    ENDLOOP.
    rs_metrics-id_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-carriers INTO DATA(carrier).
      LOOP AT work ASSIGNING <row> WHERE carrier_id = carrier.
        rs_metrics-check-carrier_hits += 1.
      ENDLOOP.
    ENDLOOP.
    rs_metrics-carrier_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-airports INTO DATA(airport).
      LOOP AT work ASSIGNING <row> WHERE airport_to = airport.
        rs_metrics-check-destination_hits += 1.
      ENDLOOP.
    ENDLOOP.
    rs_metrics-destination_us = elapsed_us( started ).

    started = utclong_current( ).
    DELETE work WHERE carrier_id = reload_carrier.
    INSERT LINES OF is_workload-replacements INTO TABLE work.
    rs_metrics-refresh_us = elapsed_us( started ).

    rs_metrics-check-rows_after = lines( work ).
    LOOP AT work ASSIGNING <row> WHERE carrier_id = reload_carrier.
      rs_metrics-check-updated_quantity += <row>-quantity.
    ENDLOOP.
  ENDMETHOD.

  METHOD measure_hash.
    DATA work TYPE ty_hash_carrier.
    FIELD-SYMBOLS <row> TYPE ty_row.

    DATA(started) = utclong_current( ).
    INSERT LINES OF it_seed INTO TABLE work.
    LOOP AT work ASSIGNING <row> USING KEY by_carrier WHERE carrier_id = reload_carrier.
      EXIT.
    ENDLOOP.
    rs_metrics-build_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-ids INTO DATA(id).
      READ TABLE work ASSIGNING <row> WITH TABLE KEY request_id = id.
      IF sy-subrc = 0.
        rs_metrics-check-id_hits += 1.
        rs_metrics-check-id_quantity += <row>-quantity.
      ENDIF.
    ENDLOOP.
    rs_metrics-id_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-carriers INTO DATA(carrier).
      LOOP AT work ASSIGNING <row> USING KEY by_carrier WHERE carrier_id = carrier.
        rs_metrics-check-carrier_hits += 1.
      ENDLOOP.
    ENDLOOP.
    rs_metrics-carrier_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-airports INTO DATA(airport).
      LOOP AT work ASSIGNING <row> WHERE airport_to = airport.
        rs_metrics-check-destination_hits += 1.
      ENDLOOP.
    ENDLOOP.
    rs_metrics-destination_us = elapsed_us( started ).

    started = utclong_current( ).
    DELETE work USING KEY by_carrier WHERE carrier_id = reload_carrier.
    INSERT LINES OF is_workload-replacements INTO TABLE work.
    LOOP AT work ASSIGNING <row> USING KEY by_carrier WHERE carrier_id = reload_carrier.
      EXIT.
    ENDLOOP.
    rs_metrics-refresh_us = elapsed_us( started ).

    rs_metrics-check-rows_after = lines( work ).
    LOOP AT work ASSIGNING <row> USING KEY by_carrier WHERE carrier_id = reload_carrier.
      rs_metrics-check-updated_quantity += <row>-quantity.
    ENDLOOP.
  ENDMETHOD.

  METHOD measure_hash_plus.
    DATA work TYPE zcl_s4d401_flight_buffer=>ty_indexed_rows.
    FIELD-SYMBOLS <row> TYPE ty_row.

    DATA(started) = utclong_current( ).
    INSERT LINES OF it_seed INTO TABLE work.
    LOOP AT work ASSIGNING <row> USING KEY by_carrier WHERE carrier_id = reload_carrier.
      EXIT.
    ENDLOOP.
    LOOP AT work ASSIGNING <row> USING KEY by_destination WHERE airport_to = first_airport.
      EXIT.
    ENDLOOP.
    rs_metrics-build_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-ids INTO DATA(id).
      READ TABLE work ASSIGNING <row> WITH TABLE KEY request_id = id.
      IF sy-subrc = 0.
        rs_metrics-check-id_hits += 1.
        rs_metrics-check-id_quantity += <row>-quantity.
      ENDIF.
    ENDLOOP.
    rs_metrics-id_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-carriers INTO DATA(carrier).
      LOOP AT work ASSIGNING <row> USING KEY by_carrier WHERE carrier_id = carrier.
        rs_metrics-check-carrier_hits += 1.
      ENDLOOP.
    ENDLOOP.
    rs_metrics-carrier_us = elapsed_us( started ).

    started = utclong_current( ).
    LOOP AT is_workload-airports INTO DATA(airport).
      LOOP AT work ASSIGNING <row> USING KEY by_destination WHERE airport_to = airport.
        rs_metrics-check-destination_hits += 1.
      ENDLOOP.
    ENDLOOP.
    rs_metrics-destination_us = elapsed_us( started ).

    started = utclong_current( ).
    DELETE work USING KEY by_carrier WHERE carrier_id = reload_carrier.
    INSERT LINES OF is_workload-replacements INTO TABLE work.
    LOOP AT work ASSIGNING <row> USING KEY by_carrier WHERE carrier_id = reload_carrier.
      EXIT.
    ENDLOOP.
    LOOP AT work ASSIGNING <row> USING KEY by_destination WHERE airport_to = first_airport.
      EXIT.
    ENDLOOP.
    rs_metrics-refresh_us = elapsed_us( started ).

    rs_metrics-check-rows_after = lines( work ).
    LOOP AT work ASSIGNING <row> USING KEY by_carrier WHERE carrier_id = reload_carrier.
      rs_metrics-check-updated_quantity += <row>-quantity.
    ENDLOOP.
  ENDMETHOD.

  METHOD if_oo_adt_classrun~main.
    TYPES ty_sizes TYPE STANDARD TABLE OF i WITH EMPTY KEY.
    TYPES ty_variants TYPE STANDARD TABLE OF ty_variant WITH EMPTY KEY.
    DATA(sizes) = VALUE ty_sizes( ( 10000 ) ( 100000 ) ).
    DATA(variants) = VALUE ty_variants( ( 'STANDARD' ) ( 'SORTED' ) ( 'HASH_CARR' ) ( 'HASH_BOTH' ) ).
    DATA samples TYPE ty_samples.
    DATA equivalent TYPE abap_bool VALUE abap_true.

    LOOP AT sizes INTO DATA(size).
      IF benchmark_size <> 0 AND benchmark_size <> size.
        CONTINUE.
      ENDIF.

      DATA(seed) = make_rows( size ).
      DATA(workload) = make_workload( seed ).
      DO 4 TIMES.
        DATA(repetition) = sy-index - 1.
        DATA reference TYPE ty_check.
        CLEAR reference.

        LOOP AT variants INTO DATA(variant).
          IF variant_filter IS NOT INITIAL AND variant_filter <> variant.
            CONTINUE.
          ENDIF.

          DATA(metrics) = SWITCH ty_metrics( variant
            WHEN 'STANDARD' THEN measure_standard( it_seed = seed is_workload = workload )
            WHEN 'SORTED' THEN measure_sorted( it_seed = seed is_workload = workload )
            WHEN 'HASH_CARR' THEN measure_hash( it_seed = seed is_workload = workload )
            WHEN 'HASH_BOTH' THEN measure_hash_plus( it_seed = seed is_workload = workload ) ).

          IF reference IS INITIAL.
            reference = metrics-check.
          ELSEIF metrics-check <> reference.
            equivalent = abap_false.
          ENDIF.

          IF repetition > 0.
            APPEND VALUE #( data_rows = size repetition = repetition
                            variant = variant metrics = metrics ) TO samples.
          ENDIF.
        ENDLOOP.
      ENDDO.
      FREE seed.
    ENDLOOP.

    out->write( data = samples name = `Laufzeiten in Mikrosekunden je Messphase` ).
    IF variant_filter IS INITIAL.
      out->write( data = equivalent name = `Kontrollwerte der Varianten identisch` ).
    ENDIF.
  ENDMETHOD.
ENDCLASS.

