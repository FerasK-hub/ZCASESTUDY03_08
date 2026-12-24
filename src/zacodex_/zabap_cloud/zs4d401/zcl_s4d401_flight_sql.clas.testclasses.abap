*"* use this source file for your ABAP unit test classes
CLASS ltc_flight_sql DEFINITION FINAL
  FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    DATA options TYPE zcl_s4d401_flight_sql=>ty_options.

    METHODS setup.
    METHODS b01_unique_detail          FOR TESTING.
    METHODS b02_airport_states         FOR TESTING.
    METHODS b03_class_boundary         FOR TESTING.
    METHODS b04_exchange_rate          FOR TESTING.
    METHODS b05_missing_rate           FOR TESTING.
    METHODS b06_empty_result           FOR TESTING.
    METHODS b07_reference_totals       FOR TESTING.
    METHODS b08_filters_and_sorting    FOR TESTING.
    METHODS service_level_breakdown   FOR TESTING.
ENDCLASS.

CLASS ltc_flight_sql IMPLEMENTATION.
  METHOD setup.
    options = VALUE #( target_currency = 'EUR'
                       rate_date       = zcl_s4d401_flight_sql=>demo_rate_date
                       rate_type       = zcl_s4d401_flight_sql=>demo_rate_type
                       min_group_size  = 1 ).
  ENDMETHOD.

  METHOD b01_unique_detail.
    DATA(details) = zcl_s4d401_flight_sql=>read_details( options ).
    cl_abap_unit_assert=>assert_equals( act = lines( details ) exp = 12
      msg = 'Führe zuerst ZCL_S4D401_FLIGHT_SEED mit F9 im selben Mandanten aus.' ).

    DATA ids TYPE HASHED TABLE OF zs4d401_req-request_id WITH UNIQUE KEY table_line.
    LOOP AT details INTO DATA(row).
      INSERT row-request_id INTO TABLE ids.
      cl_abap_unit_assert=>assert_subrc( exp = 0 ).
    ENDLOOP.
    SELECT request_id FROM zs4d401_req INTO TABLE @DATA(base_ids).
    cl_abap_unit_assert=>assert_equals( act = lines( ids ) exp = lines( base_ids ) ).
    LOOP AT base_ids INTO DATA(base_id).
      cl_abap_unit_assert=>assert_true( xsdbool( line_exists( ids[ table_line = base_id-request_id ] ) ) ).
    ENDLOOP.
  ENDMETHOD.

  METHOD b02_airport_states.
    DATA(details) = zcl_s4d401_flight_sql=>read_details( options ).
    DATA(missing) = details[ request_id = 'R-000004' ].
    DATA(empty) = details[ request_id = 'R-000005' ].

    cl_abap_unit_assert=>assert_equals( act = missing-airport_to exp = 'ZZZ' ).
    cl_abap_unit_assert=>assert_equals( act = missing-to_status exp = 'MISSING' ).
    cl_abap_unit_assert=>assert_initial( missing-to_time_zone ).
    cl_abap_unit_assert=>assert_equals( act = missing-from_status exp = 'OK' ).

    cl_abap_unit_assert=>assert_equals( act = empty-airport_from exp = 'QZZ' ).
    cl_abap_unit_assert=>assert_equals( act = empty-from_status exp = 'EMPTY_NAME' ).
    cl_abap_unit_assert=>assert_initial( empty-from_name ).
    cl_abap_unit_assert=>assert_equals( act = empty-from_time_zone exp = 'CET' ).
    cl_abap_unit_assert=>assert_equals( act = empty-to_status exp = 'OK' ).
  ENDMETHOD.

  METHOD b03_class_boundary.
    DATA(details) = zcl_s4d401_flight_sql=>read_details( options ).
    DATA(row119) = details[ request_id = 'R-000001' ].
    DATA(row120) = details[ request_id = 'R-000002' ].
    DATA(row121) = details[ request_id = 'R-000003' ].

    cl_abap_unit_assert=>assert_equals( act = row119-duration_minutes
      exp = CONV zcl_s4d401_flight_sql=>ty_minutes( 119 ) ).
    cl_abap_unit_assert=>assert_equals( act = row120-duration_minutes
      exp = CONV zcl_s4d401_flight_sql=>ty_minutes( 120 ) ).
    cl_abap_unit_assert=>assert_equals( act = row121-duration_minutes
      exp = CONV zcl_s4d401_flight_sql=>ty_minutes( 121 ) ).
    cl_abap_unit_assert=>assert_equals( act = row119-flight_class exp = 'SHORT' ).
    cl_abap_unit_assert=>assert_equals( act = row120-flight_class exp = 'LONG' ).
    cl_abap_unit_assert=>assert_equals( act = row121-flight_class exp = 'LONG' ).
    cl_abap_unit_assert=>assert_equals( act = row120-duration_seconds
      exp = CONV zcl_s4d401_flight_sql=>ty_seconds( 7200 ) ).
  ENDMETHOD.

  METHOD b04_exchange_rate.
    DATA(details_eur) = zcl_s4d401_flight_sql=>read_details( options ).
    DATA(eur) = details_eur[ request_id = 'R-000001' ].
    DATA(usd_to_eur) = details_eur[ request_id = 'R-000003' ].

    cl_abap_unit_assert=>assert_equals( act = eur-target_amount
      exp = CONV zcl_s4d401_flight_sql=>ty_money( '12.53' ) ).
    cl_abap_unit_assert=>assert_equals( act = eur-target_amount exp = eur-source_amount ).
    cl_abap_unit_assert=>assert_equals( act = eur-fx_status exp = 'OK' ).

    cl_abap_unit_assert=>assert_equals( act = usd_to_eur-fx_status exp = 'OK'
    msg = 'Für den Demo-Stichtag und Kurstyp muss im Mandanten ein USD-EUR-Kurs verwendbar sein.' ).
    cl_abap_unit_assert=>assert_equals( act = usd_to_eur-source_currency exp = 'USD' ).
    cl_abap_unit_assert=>assert_equals( act = usd_to_eur-target_currency exp = 'EUR' ).
    cl_abap_unit_assert=>assert_true( xsdbool( usd_to_eur-target_amount > 0 ) ).

    options-target_currency = 'USD'.
    DATA(details_usd) = zcl_s4d401_flight_sql=>read_details( options ).
    DATA(usd) = details_usd[ request_id = 'R-000003' ].
    cl_abap_unit_assert=>assert_equals( act = usd-target_amount exp = usd-source_amount ).
    cl_abap_unit_assert=>assert_equals( act = usd-target_currency exp = 'USD' ).
    cl_abap_unit_assert=>assert_equals( act = usd-fx_status exp = 'OK' ).
  ENDMETHOD.

  METHOD b05_missing_rate.
    options-rate_date = zcl_s4d401_flight_sql=>missing_rate_date.
    options-rate_type = zcl_s4d401_flight_sql=>missing_rate_type.
    options-by_service = abap_true.
    DATA(details) = zcl_s4d401_flight_sql=>read_details( options ).
    DATA(groups) = zcl_s4d401_flight_sql=>read_summary( options ).
    DATA(missing) = details[ request_id = 'R-000003' ].
    DATA(unconverted) = REDUCE i( INIT n = 0 FOR row IN groups NEXT n = n + row-missing_rate_count ).
    DATA(only_usd) = groups[ carrier_id = 'SQ' flight_class = 'SHORT' service_group = 'EXPRESS' ].
    DATA(mixed) = groups[ carrier_id = 'SQ' flight_class = 'LONG' service_group = 'STANDARD' ].

    cl_abap_unit_assert=>assert_equals( act = missing-fx_status exp = 'NO_RATE'
      msg = 'Der Negativstichtag muss im Trainingsmandanten ohne verwendbaren USD-EUR-Kurs liegen.' ).
    cl_abap_unit_assert=>assert_initial( missing-target_amount ).
    cl_abap_unit_assert=>assert_equals( act = unconverted exp = 5 ).
    cl_abap_unit_assert=>assert_equals( act = only_usd-converted_count exp = 0 ).
    cl_abap_unit_assert=>assert_equals( act = only_usd-missing_rate_count exp = 2 ).
    cl_abap_unit_assert=>assert_initial( only_usd-target_sum ).
    cl_abap_unit_assert=>assert_equals( act = mixed-converted_count exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = mixed-missing_rate_count exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = mixed-target_sum
      exp = CONV zcl_s4d401_flight_sql=>ty_money( '110.00' ) ).
  ENDMETHOD.

  METHOD b06_empty_result.
    options-carriers = VALUE #( ( sign = 'I' option = 'EQ' low = 'QQQ' ) ).
    cl_abap_unit_assert=>assert_initial( zcl_s4d401_flight_sql=>read_details( options ) ).
    cl_abap_unit_assert=>assert_initial( zcl_s4d401_flight_sql=>read_summary( options ) ).
    cl_abap_unit_assert=>assert_initial( zcl_s4d401_flight_sql=>read_reference( options ) ).
  ENDMETHOD.

  METHOD b07_reference_totals.
    DATA(groups) = zcl_s4d401_flight_sql=>read_summary( options ).
    cl_abap_unit_assert=>assert_equals( act = groups
      exp = zcl_s4d401_flight_sql=>read_reference( options ) ).
    DATA(lh_long) = groups[ carrier_id = 'LH' flight_class = 'LONG' ].
    cl_abap_unit_assert=>assert_equals( act = lh_long-request_count exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = lh_long-total_quantity
      exp = CONV zcl_s4d401_flight_sql=>ty_quantity_sum( '11.000' ) ).
    cl_abap_unit_assert=>assert_equals( act = lh_long-avg_minutes
      exp = CONV zcl_s4d401_flight_sql=>ty_minutes( '130.333' ) ).
  ENDMETHOD.

  METHOD b08_filters_and_sorting.
    DATA(groups) = zcl_s4d401_flight_sql=>read_summary( options ).
    cl_abap_unit_assert=>assert_equals( act = lines( groups ) exp = 4 ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 1 ]-carrier_id exp = 'LH' ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 1 ]-flight_class exp = 'LONG' ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 2 ]-carrier_id exp = 'LH' ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 2 ]-flight_class exp = 'SHORT' ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 3 ]-carrier_id exp = 'SQ' ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 3 ]-flight_class exp = 'LONG' ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 4 ]-carrier_id exp = 'SQ' ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 4 ]-flight_class exp = 'SHORT' ).

    options-carriers = VALUE #( ( sign = 'I' option = 'EQ' low = 'LH' ) ).
    options-departures = VALUE #( (
      sign = 'I' option = 'BT'
      low  = CONV utclong( '2025-03-01 08:00:00' )
      high = CONV utclong( '2025-03-01 08:59:59' ) ) ).
    options-min_group_size = 2.
    DATA(details) = zcl_s4d401_flight_sql=>read_details( options ).
    groups = zcl_s4d401_flight_sql=>read_summary( options ).

    cl_abap_unit_assert=>assert_equals( act = lines( details ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = details[ 1 ]-request_id exp = 'R-000001' ).
    cl_abap_unit_assert=>assert_equals( act = details[ 2 ]-request_id exp = 'R-000002' ).
    cl_abap_unit_assert=>assert_equals( act = details[ 3 ]-request_id exp = 'R-000003' ).
    cl_abap_unit_assert=>assert_equals( act = lines( groups ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 1 ]-carrier_id exp = 'LH' ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 1 ]-flight_class exp = 'LONG' ).
    cl_abap_unit_assert=>assert_equals( act = groups[ 1 ]-request_count exp = 2 ).
  ENDMETHOD.

  METHOD service_level_breakdown.
    DATA(base) = zcl_s4d401_flight_sql=>read_summary( options ).
    options-by_service = abap_true.
    DATA(split) = zcl_s4d401_flight_sql=>read_summary( options ).
    cl_abap_unit_assert=>assert_equals( act = lines( split ) exp = 8 ).
    cl_abap_unit_assert=>assert_equals( act = split
      exp = zcl_s4d401_flight_sql=>read_reference( options ) ).

    LOOP AT base INTO DATA(parent).
      DATA(express) = split[ carrier_id = parent-carrier_id
                             flight_class = parent-flight_class service_group = 'EXPRESS' ].
      DATA(standard) = split[ carrier_id = parent-carrier_id
                              flight_class = parent-flight_class service_group = 'STANDARD' ].
      cl_abap_unit_assert=>assert_equals( act = express-request_count + standard-request_count
        exp = parent-request_count ).
      cl_abap_unit_assert=>assert_equals( act = express-total_quantity + standard-total_quantity
        exp = parent-total_quantity ).
      cl_abap_unit_assert=>assert_equals( act = express-target_sum + standard-target_sum
        exp = parent-target_sum ).
    ENDLOOP.

    options-min_group_size = 2.
    DATA(filtered) = zcl_s4d401_flight_sql=>read_summary( options ).
    cl_abap_unit_assert=>assert_equals( act = lines( filtered ) exp = 4 ).
    cl_abap_unit_assert=>assert_equals( act = filtered[ 1 ]-service_group exp = 'EXPRESS' ).
    options-by_service = abap_false.
    cl_abap_unit_assert=>assert_equals( act = zcl_s4d401_flight_sql=>read_summary( options ) exp = base ).
  ENDMETHOD.
ENDCLASS.

