CLASS zcl_s4d401_flight_import DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

    TYPES ty_lines TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    TYPES ty_request_id TYPE c LENGTH 8.
    TYPES ty_time_zone TYPE c LENGTH 6.
    TYPES ty_quantity TYPE p LENGTH 4 DECIMALS 3.
    TYPES ty_unit_price TYPE p LENGTH 4 DECIMALS 2.
    TYPES ty_amount TYPE p LENGTH 6 DECIMALS 2.

    CONSTANTS:
      BEGIN OF decimal_mode,
        dot   TYPE string VALUE 'DOT',
        comma TYPE string VALUE 'COMMA',
      END OF decimal_mode.

    TYPES:
      BEGIN OF ty_local_time,
        date_value TYPE d,
        time_value TYPE t,
        is_dst     TYPE abap_bool,
      END OF ty_local_time,
      BEGIN OF ty_request,
        request_id     TYPE ty_request_id,
        carrier_id     TYPE c LENGTH 3,
        departure_airport TYPE c LENGTH 3,
        arrival_airport   TYPE c LENGTH 3,
        service_level  TYPE c LENGTH 8,
        quantity       TYPE ty_quantity,
        unit_price     TYPE ty_unit_price,
        currency       TYPE c LENGTH 3,
        departure_utc  TYPE utclong,
        arrival_utc    TYPE utclong,
        description    TYPE string,
        amount         TYPE ty_amount,
        duration_seconds TYPE int8,
        departure_local  TYPE ty_local_time,
        arrival_local    TYPE ty_local_time,
      END OF ty_request,
      ty_requests TYPE STANDARD TABLE OF ty_request WITH EMPTY KEY,
      BEGIN OF ty_error,
        line_number TYPE i,
        code        TYPE zcx_s4d401_import=>ty_code,
        field_name  TYPE string,
        message     TYPE string,
        cause       TYPE REF TO zcx_s4d401_import,
      END OF ty_error,
      ty_errors TYPE STANDARD TABLE OF ty_error WITH EMPTY KEY,
      BEGIN OF ty_result,
        time_zone TYPE ty_time_zone,
        requests  TYPE ty_requests,
        errors    TYPE ty_errors,
      END OF ty_result.

    "! Importiert elf semikolongetrennte Felder pro Zeile.
    "! @parameter it_lines | Eingabezeilen inklusive ihrer ursprünglichen Reihenfolge.
    "! @parameter iv_time_zone | SAP-Zeitzone für die lokale Anzeige.
    "! @parameter iv_decimal_mode | DOT für Dezimalpunkt oder COMMA für Dezimalkomma.
    "! @parameter rs_result | Gültige Anfragen und Zeilenfehler mit Fehlercode und T100-Text.
    "! @raising zcx_s4d401_import | Die Anzeigezeitzone oder der Dezimalmodus ist ungültig.
    CLASS-METHODS import_lines
      IMPORTING
        it_lines        TYPE ty_lines
        iv_time_zone    TYPE ty_time_zone DEFAULT 'CET'
        iv_decimal_mode TYPE string       DEFAULT 'DOT'
      RETURNING VALUE(rs_result) TYPE ty_result
      RAISING zcx_s4d401_import.

  PRIVATE SECTION.
    CLASS-METHODS parse_line
      IMPORTING
        iv_line              TYPE string
        iv_time_zone         TYPE ty_time_zone
        iv_decimal_separator TYPE c
      RETURNING VALUE(rs_request) TYPE ty_request
      RAISING zcx_s4d401_import.

    CLASS-METHODS check_identifier
      IMPORTING
        iv_text    TYPE string
        iv_pattern TYPE string
        iv_field   TYPE string
      RAISING zcx_s4d401_import.

    CLASS-METHODS parse_positive
      IMPORTING
        iv_text              TYPE string
        iv_integer_digits    TYPE i
        iv_decimal_places    TYPE i
        iv_decimal_separator TYPE c
        iv_field             TYPE string
      RETURNING VALUE(rv_value) TYPE decfloat34
      RAISING zcx_s4d401_import.

    CLASS-METHODS parse_utc
      IMPORTING
        iv_text  TYPE string
        iv_field TYPE string
      RETURNING VALUE(rv_utc) TYPE utclong
      RAISING zcx_s4d401_import.

    CLASS-METHODS to_local
      IMPORTING
        iv_utc       TYPE utclong
        iv_time_zone TYPE ty_time_zone
        iv_field     TYPE string
      RETURNING VALUE(rs_local) TYPE ty_local_time
      RAISING zcx_s4d401_import.
ENDCLASS.

CLASS zcl_s4d401_flight_import IMPLEMENTATION.
  METHOD import_lines.
    DATA decimal_separator TYPE c LENGTH 1.
    CASE iv_decimal_mode.
      WHEN decimal_mode-dot.
        decimal_separator = '.'.
      WHEN decimal_mode-comma.
        decimal_separator = ','.
      WHEN OTHERS.
        RAISE EXCEPTION NEW zcx_s4d401_import(
          iv_code  = zcx_s4d401_import=>reason-decimal_mode
          iv_field = iv_decimal_mode ).
    ENDCASE.

    IF iv_time_zone IS INITIAL.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-time_zone ).
    ENDIF.

    TRY.
        DATA(probe) = to_local(
          iv_utc = CONV utclong( '2024-01-15 12:00:00' )
          iv_time_zone = iv_time_zone
          iv_field = CONV string( iv_time_zone ) ).
      CATCH zcx_s4d401_import INTO DATA(config_error).
        RAISE EXCEPTION NEW zcx_s4d401_import(
          iv_code = zcx_s4d401_import=>reason-time_zone
          iv_field = CONV string( iv_time_zone )
          previous = config_error ).
    ENDTRY.
    IF probe-date_value IS INITIAL.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-time_zone
        iv_field = CONV string( iv_time_zone ) ).
    ENDIF.

    rs_result-time_zone = iv_time_zone.
    DATA seen_ids TYPE HASHED TABLE OF ty_request_id WITH UNIQUE KEY table_line.

    LOOP AT it_lines INTO DATA(line).
      DATA(line_number) = sy-tabix.

      TRY.
          DATA(request) = parse_line(
            iv_line              = line
            iv_time_zone         = iv_time_zone
            iv_decimal_separator = decimal_separator ).

          INSERT request-request_id INTO TABLE seen_ids.
          IF sy-subrc <> 0.
            RAISE EXCEPTION NEW zcx_s4d401_import(
              iv_code = zcx_s4d401_import=>reason-duplicate
              iv_field = CONV string( request-request_id ) ).
          ENDIF.

          APPEND request TO rs_result-requests.
        CATCH zcx_s4d401_import INTO DATA(error).
          APPEND VALUE #( line_number = line_number
                          code        = error->code
                          field_name  = error->field_name
                          message     = error->get_text( )
                          cause       = error ) TO rs_result-errors.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD parse_line.
    IF count( val = iv_line sub = ';' ) <> 10.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-field_count ).
    ENDIF.
    IF iv_line CS '"'.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-quotes ).
    ENDIF.

    DATA fields TYPE ty_lines.
    SPLIT iv_line AT ';' INTO TABLE fields.
    IF lines( fields ) = 10.
      APPEND `` TO fields.
    ENDIF.
    LOOP AT fields ASSIGNING FIELD-SYMBOL(<field>).
      REPLACE ALL OCCURRENCES OF PCRE '\A\s+|\s+\z' IN <field> WITH ``.
    ENDLOOP.

    check_identifier( iv_text = fields[ 1 ] iv_pattern = 'R-[0-9]{6}'
                      iv_field = 'RequestID' ).
    check_identifier( iv_text = fields[ 2 ] iv_pattern = '[A-Za-z0-9]{2,3}'
                      iv_field = 'CarrierID' ).
    check_identifier( iv_text = fields[ 3 ] iv_pattern = '[A-Za-z]{3}'
                      iv_field = 'DepartureAirport' ).
    check_identifier( iv_text = fields[ 4 ] iv_pattern = '[A-Za-z]{3}'
                      iv_field = 'ArrivalAirport' ).
    rs_request-request_id = fields[ 1 ].
    rs_request-carrier_id = to_upper( fields[ 2 ] ).
    rs_request-departure_airport = to_upper( fields[ 3 ] ).
    rs_request-arrival_airport = to_upper( fields[ 4 ] ).

    IF fields[ 5 ] <> 'STANDARD' AND fields[ 5 ] <> 'EXPRESS'.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-service_level
        iv_field = 'ServiceLevel' ).
    ENDIF.
    rs_request-service_level = fields[ 5 ].
    rs_request-quantity = parse_positive( iv_text = fields[ 6 ]
      iv_integer_digits = 3 iv_decimal_places = 3
      iv_decimal_separator = iv_decimal_separator iv_field = 'Quantity' ).
    rs_request-unit_price = parse_positive( iv_text = fields[ 7 ]
      iv_integer_digits = 5 iv_decimal_places = 2
      iv_decimal_separator = iv_decimal_separator iv_field = 'UnitPrice' ).

    IF fields[ 8 ] <> 'EUR' AND fields[ 8 ] <> 'USD'.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-currency
        iv_field = 'Currency' ).
    ENDIF.
    rs_request-currency = fields[ 8 ].

    rs_request-departure_utc = parse_utc( iv_text = fields[ 9 ]
                                         iv_field = 'DepartureUTC' ).
    rs_request-arrival_utc = parse_utc( iv_text = fields[ 10 ]
                                       iv_field = 'ArrivalUTC' ).
    IF rs_request-arrival_utc < rs_request-departure_utc.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-time_order
        iv_field = 'ArrivalUTC' ).
    ENDIF.

    IF fields[ 11 ] IS INITIAL OR strlen( fields[ 11 ] ) > 80.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-description
        iv_field = 'Description' ).
    ENDIF.
    rs_request-description = fields[ 11 ].

    DATA(raw_amount) = CONV decfloat34( rs_request-quantity )
                     * CONV decfloat34( rs_request-unit_price ).
    rs_request-amount = round( val = raw_amount dec = 2
                               mode = cl_abap_math=>round_half_up ).
    rs_request-duration_seconds = CONV int8( utclong_diff(
      high = rs_request-arrival_utc low = rs_request-departure_utc ) ).
    rs_request-departure_local = to_local( iv_utc = rs_request-departure_utc
      iv_time_zone = iv_time_zone iv_field = 'DepartureUTC' ).
    rs_request-arrival_local = to_local( iv_utc = rs_request-arrival_utc
      iv_time_zone = iv_time_zone iv_field = 'ArrivalUTC' ).
  ENDMETHOD.

  METHOD check_identifier.
    IF NOT matches( val = iv_text pcre = iv_pattern ).
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-identifier
        iv_field = iv_field ).
    ENDIF.
  ENDMETHOD.

  METHOD parse_positive.
    DATA(number_pattern) = |[0-9]+(?:[{ iv_decimal_separator }][0-9]+)?|.
    IF NOT matches( val = iv_text pcre = number_pattern ).
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-number_format
        iv_field = iv_field ).
    ENDIF.

    DATA whole TYPE string.
    DATA fraction TYPE string.
    SPLIT iv_text AT iv_decimal_separator INTO whole fraction.
    IF strlen( fraction ) > iv_decimal_places.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-decimal_places
        iv_field = iv_field ).
    ENDIF.

    SHIFT whole LEFT DELETING LEADING '0'.
    IF whole IS INITIAL.
      whole = '0'.
    ENDIF.
    IF strlen( whole ) > iv_integer_digits.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-number_range
        iv_field = iv_field ).
    ENDIF.

    IF fraction IS INITIAL.
      rv_value = CONV decfloat34( whole ).
    ELSE.
      rv_value = CONV decfloat34( |{ whole }.{ fraction }| ).
    ENDIF.
    IF rv_value <= 0.
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-number_range
        iv_field = iv_field ).
    ENDIF.
  ENDMETHOD.

  METHOD parse_utc.
    IF NOT matches( val = iv_text
                    pcre = '[0-9]{8}(?:[01][0-9]|2[0-3])[0-5][0-9][0-5][0-9]' ).
      RAISE EXCEPTION NEW zcx_s4d401_import(
        iv_code = zcx_s4d401_import=>reason-timestamp
        iv_field = iv_field ).
    ENDIF.

    DATA(date_value) = CONV d( substring( val = iv_text len = 8 ) ).
    DATA(time_value) = CONV t( substring( val = iv_text off = 8 len = 6 ) ).
    TRY.
        CONVERT DATE date_value TIME time_value TIME ZONE 'UTC' INTO UTCLONG rv_utc.
      CATCH cx_sy_conversion_no_date cx_sy_conversion_no_time
            cx_sy_conversion_no_date_time INTO DATA(cause).
        RAISE EXCEPTION NEW zcx_s4d401_import(
          iv_code = zcx_s4d401_import=>reason-timestamp
          iv_field = iv_field
          previous = cause ).
    ENDTRY.
  ENDMETHOD.

  METHOD to_local.
    TRY.
        CONVERT UTCLONG iv_utc INTO DATE rs_local-date_value
          TIME rs_local-time_value DAYLIGHT SAVING TIME rs_local-is_dst
          TIME ZONE iv_time_zone.
      CATCH cx_sy_conversion_no_date_time INTO DATA(cause).
        RAISE EXCEPTION NEW zcx_s4d401_import(
          iv_code = zcx_s4d401_import=>reason-local_time
          iv_field = iv_field
          previous = cause ).
    ENDTRY.
  ENDMETHOD.

  METHOD if_oo_adt_classrun~main.
    DATA(input) = VALUE ty_lines(
      ( ` R-000001 ; lh ; ham ; ber ; STANDARD ; 1.250 ; 10.02 ; EUR ; 20240331003000 ; 20240331013000 ; Grüße aus Hamburg ` )
      ( `R-000002;SQ;FRA;SIN;EXPRESS;1,5;12.00;USD;20251231233000;20260101003000;Zahlenfehler` )
      ( `R-000002;SQ;FRA;SIN;EXPRESS;1.5;12.00;USD;20251231233000;20260101003000;Jahreswechsel` )
      ( `R-000001;LH;HAM;BER;STANDARD;1;10;EUR;20250115120000;20250115130000;Doppelt` )
      ( `R-000003;LH;HAM` )
      ( `R-0003;LH;HAM;BER;STANDARD;1;10;EUR;20250115120000;20250115130000;Kennung` )
      ( `R-000003;L H;HAM;BER;STANDARD;1;10;EUR;20250115120000;20250115130000;Leerzeichen` )
      ( `R-000003;LH;HAM;BER;STANDARD;abc;10;EUR;20250115120000;20250115130000;Zahl` )
      ( `R-000003;LH;HAM;BER;STANDARD;1000;10;EUR;20250115120000;20250115130000;Grenzwert` )
      ( `R-000003;LH;HAM;BER;STANDARD;1.2500;10;EUR;20250115120000;20250115130000;Präzision` )
      ( |R-000003;LH;HAM;BER;STANDARD;1;10;EUR;20250115120000;20250115130000;{ repeat( val = 'ä' occ = 81 ) }| )
      ( `R-000003;LH;HAM;BER;STANDARD;1;10;EUR;20250230120000;20250301130000;Kalenderdatum` )
      ( `R-000003;LH;HAM;BER;STANDARD;1;10;EUR;20250115120000;20250115115959;Reihenfolge` )
      ( `R-000003;LH;HAM;BER;STANDARD;2;10;EUR;20250115120000;20250115130000;Import läuft weiter` ) ).

    TRY.
        DATA(result) = import_lines( it_lines = input ).
        out->write( data = result-time_zone name = CONV string( TEXT-001 ) ).
        out->write( data = result-requests name = CONV string( TEXT-002 ) ).
        out->write( data = lines( result-errors ) name = CONV string( TEXT-003 ) ).
        LOOP AT result-errors INTO DATA(error).
          out->write( data = |{ error-line_number } — { error-message }|
                      name = CONV string( TEXT-004 ) ).
        ENDLOOP.

        DATA(comma_result) = import_lines(
          iv_decimal_mode = decimal_mode-comma
          it_lines = VALUE #( (
            `R-000004;LH;HAM;BER;STANDARD;1,250;10,02;EUR;20250115120000;20250115130000;Dezimalkomma` ) ) ).
        out->write( data = comma_result-requests name = |{ TEXT-002 } (COMMA)| ).
        out->write( data = lines( comma_result-errors ) name = |{ TEXT-003 } (COMMA)| ).
      CATCH zcx_s4d401_import INTO DATA(config_error).
        out->write( data = config_error->get_text( ) name = CONV string( TEXT-005 ) ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

