CLASS ltc_flight_import DEFINITION FINAL
  FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS a01_valid              FOR TESTING RAISING zcx_s4d401_import.
    METHODS a02_normalization      FOR TESTING RAISING zcx_s4d401_import.
    METHODS a03_field_format       FOR TESTING RAISING zcx_s4d401_import.
    METHODS a04_decimal_values     FOR TESTING RAISING zcx_s4d401_import.
    METHODS a05_description        FOR TESTING RAISING zcx_s4d401_import.
    METHODS a06_timestamps         FOR TESTING RAISING zcx_s4d401_import.
    METHODS a07_calendar_boundary  FOR TESTING RAISING zcx_s4d401_import.
    METHODS a08_daylight_saving     FOR TESTING RAISING zcx_s4d401_import.
    METHODS a09_duplicates          FOR TESTING RAISING zcx_s4d401_import.
    METHODS a10_continue_on_error   FOR TESTING RAISING zcx_s4d401_import.
    METHODS a11_comma_values        FOR TESTING RAISING zcx_s4d401_import.
    METHODS a12_mixed_formats       FOR TESTING RAISING zcx_s4d401_import.
    METHODS a13_comma_limits        FOR TESTING RAISING zcx_s4d401_import.
    METHODS a14_invalid_mode        FOR TESTING.

    METHODS make_line
      IMPORTING
        iv_id          TYPE string DEFAULT 'R-000001'
        iv_carrier     TYPE string DEFAULT 'LH'
        iv_quantity    TYPE string DEFAULT '1.250'
        iv_unit_price  TYPE string DEFAULT '10.02'
        iv_departure   TYPE string DEFAULT '20250115120000'
        iv_arrival     TYPE string DEFAULT '20250115130000'
        iv_description TYPE string DEFAULT 'Grüße aus Hamburg'
      RETURNING VALUE(rv_line) TYPE string.
ENDCLASS.

CLASS ltc_flight_import IMPLEMENTATION.
  METHOD make_line.
    rv_line = |{ iv_id };{ iv_carrier };HAM;BER;STANDARD;{ iv_quantity };|
           && |{ iv_unit_price };EUR;{ iv_departure };{ iv_arrival };{ iv_description }|.
  ENDMETHOD.

  METHOD a01_valid.
    DATA(result) = zcl_s4d401_flight_import=>import_lines(
      it_lines = VALUE #( ( make_line( ) ) ) ).

    cl_abap_unit_assert=>assert_initial( result-errors ).
    cl_abap_unit_assert=>assert_equals( act = lines( result-requests ) exp = 1 ).
    DATA(request) = result-requests[ 1 ].
    cl_abap_unit_assert=>assert_equals( act = request-request_id exp = 'R-000001' ).
    cl_abap_unit_assert=>assert_equals( act = request-description exp = `Grüße aus Hamburg` ).
    cl_abap_unit_assert=>assert_equals( act = request-quantity
      exp = CONV zcl_s4d401_flight_import=>ty_quantity( '1.250' ) ).
    cl_abap_unit_assert=>assert_equals( act = request-unit_price
      exp = CONV zcl_s4d401_flight_import=>ty_unit_price( '10.02' ) ).
    cl_abap_unit_assert=>assert_equals( act = request-amount
      exp = CONV zcl_s4d401_flight_import=>ty_amount( '12.53' ) ).
  ENDMETHOD.

  METHOD a02_normalization.
    DATA(result) = zcl_s4d401_flight_import=>import_lines( it_lines = VALUE #(
      ( ` R-000001 ; lh ; ham ; bEr ; EXPRESS ; 2 ; 9 ; USD ; 20250115120000 ; 20250115130000 ;  Ein  Text  ` ) ) ).

    cl_abap_unit_assert=>assert_initial( result-errors ).
    DATA(request) = result-requests[ 1 ].
    cl_abap_unit_assert=>assert_equals( act = request-carrier_id exp = 'LH' ).
    cl_abap_unit_assert=>assert_equals( act = request-departure_airport exp = 'HAM' ).
    cl_abap_unit_assert=>assert_equals( act = request-arrival_airport exp = 'BER' ).
    cl_abap_unit_assert=>assert_equals( act = request-currency exp = 'USD' ).
    cl_abap_unit_assert=>assert_equals( act = request-description exp = `Ein  Text` ).
  ENDMETHOD.

  METHOD a03_field_format.
    DATA(result) = zcl_s4d401_flight_import=>import_lines( it_lines = VALUE #(
      ( `R-000001;LH;HAM` )
      ( make_line( iv_id = 'R-001' ) )
      ( make_line( iv_carrier = 'L H' ) )
      ( make_line( iv_description = `"Text"` ) ) ) ).

    cl_abap_unit_assert=>assert_initial( result-requests ).
    cl_abap_unit_assert=>assert_equals( act = lines( result-errors ) exp = 4 ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 1 ]-code
      exp = zcx_s4d401_import=>reason-field_count ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 2 ]-field_name exp = `RequestID` ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 3 ]-field_name exp = `CarrierID` ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 4 ]-code
      exp = zcx_s4d401_import=>reason-quotes ).
  ENDMETHOD.

  METHOD a04_decimal_values.
    DATA(result) = zcl_s4d401_flight_import=>import_lines( it_lines = VALUE #(
      ( make_line( iv_quantity = 'abc' ) )
      ( make_line( iv_quantity = '1,25' ) )
      ( make_line( iv_quantity = '1000' ) )
      ( make_line( iv_quantity = '1.2500' ) )
      ( make_line( iv_unit_price = '100000' ) )
      ( make_line( iv_unit_price = '10.001' ) )
      ( make_line( iv_quantity = '0.000' ) )
      ( make_line( iv_quantity = '999.999' iv_unit_price = '99999.99' ) ) ) ).

    DATA(expected) = VALUE zcl_s4d401_flight_import=>ty_errors(
      ( code = zcx_s4d401_import=>reason-number_format  field_name = 'Quantity' )
      ( code = zcx_s4d401_import=>reason-number_format  field_name = 'Quantity' )
      ( code = zcx_s4d401_import=>reason-number_range   field_name = 'Quantity' )
      ( code = zcx_s4d401_import=>reason-decimal_places  field_name = 'Quantity' )
      ( code = zcx_s4d401_import=>reason-number_range   field_name = 'UnitPrice' )
      ( code = zcx_s4d401_import=>reason-decimal_places  field_name = 'UnitPrice' )
      ( code = zcx_s4d401_import=>reason-number_range   field_name = 'Quantity' ) ).
    cl_abap_unit_assert=>assert_equals( act = lines( result-errors ) exp = 7 ).
    LOOP AT expected INTO DATA(expected_error).
      DATA(index) = sy-tabix.
      cl_abap_unit_assert=>assert_equals( act = result-errors[ index ]-code
        exp = expected_error-code ).
      cl_abap_unit_assert=>assert_equals( act = result-errors[ index ]-field_name
        exp = expected_error-field_name ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( act = lines( result-requests ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = result-requests[ 1 ]-amount
      exp = CONV zcl_s4d401_flight_import=>ty_amount( '99999890.00' ) ).
  ENDMETHOD.

  METHOD a05_description.
    DATA(result) = zcl_s4d401_flight_import=>import_lines( it_lines = VALUE #(
      ( make_line( iv_description = repeat( val = 'ä' occ = 81 ) ) )
      ( make_line( iv_description = `` ) )
      ( make_line( iv_description = repeat( val = 'ä' occ = 80 ) ) ) ) ).

    cl_abap_unit_assert=>assert_equals( act = lines( result-errors ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 1 ]-code
      exp = zcx_s4d401_import=>reason-description ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 2 ]-code
      exp = zcx_s4d401_import=>reason-description ).
    cl_abap_unit_assert=>assert_equals( act = strlen( result-requests[ 1 ]-description )
      exp = 80 ).
  ENDMETHOD.

  METHOD a06_timestamps.
    DATA(result) = zcl_s4d401_flight_import=>import_lines( it_lines = VALUE #(
      ( make_line( iv_departure = '20250230120000' ) )
      ( make_line( iv_departure = '20250115240000' ) )
      ( make_line( iv_arrival = '20250115115959' ) )
      ( make_line( iv_arrival = '20250115120000' ) ) ) ).

    cl_abap_unit_assert=>assert_equals( act = lines( result-errors ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 1 ]-code
      exp = zcx_s4d401_import=>reason-timestamp ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 2 ]-code
      exp = zcx_s4d401_import=>reason-timestamp ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 3 ]-code
      exp = zcx_s4d401_import=>reason-time_order ).
    cl_abap_unit_assert=>assert_equals( act = result-requests[ 1 ]-duration_seconds
      exp = CONV int8( 0 ) ).
  ENDMETHOD.

  METHOD a07_calendar_boundary.
    DATA(result) = zcl_s4d401_flight_import=>import_lines( it_lines = VALUE #( (
      make_line( iv_departure = '20251231233000' iv_arrival = '20260101003000' ) ) ) ).

    cl_abap_unit_assert=>assert_initial( result-errors ).
    DATA(request) = result-requests[ 1 ].
    cl_abap_unit_assert=>assert_equals( act = request-departure_utc
      exp = CONV utclong( '2025-12-31 23:30:00' ) ).
    cl_abap_unit_assert=>assert_equals( act = request-arrival_utc
      exp = CONV utclong( '2026-01-01 00:30:00' ) ).
    cl_abap_unit_assert=>assert_equals( act = request-duration_seconds
      exp = CONV int8( 3600 ) ).
  ENDMETHOD.

  METHOD a08_daylight_saving.
    DATA(result) = zcl_s4d401_flight_import=>import_lines(
      iv_time_zone = 'CET'
      it_lines = VALUE #( (
        make_line( iv_departure = '20240331003000' iv_arrival = '20240331013000' ) ) ) ).

    cl_abap_unit_assert=>assert_initial( result-errors ).
    DATA(request) = result-requests[ 1 ].
    cl_abap_unit_assert=>assert_equals( act = request-duration_seconds
      exp = CONV int8( 3600 ) ).
    cl_abap_unit_assert=>assert_equals( act = request-departure_local-time_value
      exp = CONV t( '013000' ) ).
    cl_abap_unit_assert=>assert_equals( act = request-arrival_local-time_value
      exp = CONV t( '033000' ) ).
    cl_abap_unit_assert=>assert_equals( act = request-departure_local-is_dst exp = abap_false ).
    cl_abap_unit_assert=>assert_equals( act = request-arrival_local-is_dst exp = abap_true ).
  ENDMETHOD.

  METHOD a09_duplicates.
    DATA(result) = zcl_s4d401_flight_import=>import_lines( it_lines = VALUE #(
      ( make_line( iv_quantity = 'x' ) )
      ( make_line( iv_description = 'Erste gültige Zeile' ) )
      ( make_line( iv_description = 'Spätere gültige Zeile' ) ) ) ).

    cl_abap_unit_assert=>assert_equals( act = lines( result-requests ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = lines( result-errors ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = result-requests[ 1 ]-description exp = `Erste gültige Zeile` ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 1 ]-line_number exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 1 ]-code
      exp = zcx_s4d401_import=>reason-number_format ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 2 ]-line_number exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 2 ]-code
      exp = zcx_s4d401_import=>reason-duplicate ).
  ENDMETHOD.

  METHOD a10_continue_on_error.
    DATA(result) = zcl_s4d401_flight_import=>import_lines( it_lines = VALUE #(
      ( make_line( iv_id = 'R-000009' ) )
      ( `unvollständig` )
      ( make_line( iv_id = 'R-000010' ) ) ) ).

    cl_abap_unit_assert=>assert_equals( act = lines( result-requests ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = result-requests[ 1 ]-request_id exp = 'R-000009' ).
    cl_abap_unit_assert=>assert_equals( act = result-requests[ 2 ]-request_id exp = 'R-000010' ).
    cl_abap_unit_assert=>assert_equals( act = lines( result-errors ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 1 ]-line_number exp = 2 ).
    cl_abap_unit_assert=>assert_bound( result-errors[ 1 ]-cause ).
  ENDMETHOD.

  METHOD a11_comma_values.
    DATA(result) = zcl_s4d401_flight_import=>import_lines(
      iv_decimal_mode = zcl_s4d401_flight_import=>decimal_mode-comma
      it_lines = VALUE #(
        ( make_line( iv_quantity = '1,250' iv_unit_price = '10,02' ) )
        ( make_line( iv_id = 'R-000002' iv_quantity = '2' iv_unit_price = '10' ) ) ) ).

    cl_abap_unit_assert=>assert_initial( result-errors ).
    cl_abap_unit_assert=>assert_equals( act = lines( result-requests ) exp = 2 ).
    DATA(request) = result-requests[ 1 ].
    cl_abap_unit_assert=>assert_equals( act = request-quantity
      exp = CONV zcl_s4d401_flight_import=>ty_quantity( '1.250' ) ).
    cl_abap_unit_assert=>assert_equals( act = request-unit_price
      exp = CONV zcl_s4d401_flight_import=>ty_unit_price( '10.02' ) ).
    cl_abap_unit_assert=>assert_equals( act = request-amount
      exp = CONV zcl_s4d401_flight_import=>ty_amount( '12.53' ) ).
  ENDMETHOD.

  METHOD a12_mixed_formats.
    DATA(mixed_input) = VALUE zcl_s4d401_flight_import=>ty_lines(
      ( make_line( iv_quantity = '1,25' iv_unit_price = '10.02' ) )
      ( make_line( iv_quantity = '1.25' iv_unit_price = '10,02' ) )
      ( make_line( iv_quantity = '1' iv_unit_price = '1.234,56' ) )
      ( make_line( iv_quantity = '1' iv_unit_price = '1,234.56' ) )
      ( make_line( iv_quantity = '1' iv_unit_price = '1 234,56' ) )
      ( make_line( iv_quantity = '1' iv_unit_price = '1,23,45' ) ) ).
    DATA(comma_result) = zcl_s4d401_flight_import=>import_lines(
      it_lines = mixed_input
      iv_decimal_mode = zcl_s4d401_flight_import=>decimal_mode-comma ).
    DATA(dot_result) = zcl_s4d401_flight_import=>import_lines(
      it_lines = mixed_input
      iv_decimal_mode = zcl_s4d401_flight_import=>decimal_mode-dot ).

    cl_abap_unit_assert=>assert_initial( comma_result-requests ).
    cl_abap_unit_assert=>assert_initial( dot_result-requests ).
    cl_abap_unit_assert=>assert_equals( act = lines( comma_result-errors ) exp = 6 ).
    cl_abap_unit_assert=>assert_equals( act = lines( dot_result-errors ) exp = 6 ).
    LOOP AT comma_result-errors INTO DATA(error).
      cl_abap_unit_assert=>assert_equals( act = error-code
        exp = zcx_s4d401_import=>reason-number_format ).
    ENDLOOP.
    LOOP AT dot_result-errors INTO error.
      cl_abap_unit_assert=>assert_equals( act = error-code
        exp = zcx_s4d401_import=>reason-number_format ).
    ENDLOOP.
  ENDMETHOD.

  METHOD a13_comma_limits.
    DATA(result) = zcl_s4d401_flight_import=>import_lines(
      iv_decimal_mode = zcl_s4d401_flight_import=>decimal_mode-comma
      it_lines = VALUE #(
        ( make_line( iv_quantity = '1,2500' iv_unit_price = '10,02' ) )
        ( make_line( iv_quantity = '1' iv_unit_price = '1,234' ) )
        ( make_line( iv_quantity = '1000,001' iv_unit_price = '10,02' ) )
        ( make_line( iv_quantity = '999,999' iv_unit_price = '99999,99' ) ) ) ).

    cl_abap_unit_assert=>assert_equals( act = lines( result-errors ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 1 ]-code
      exp = zcx_s4d401_import=>reason-decimal_places ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 2 ]-code
      exp = zcx_s4d401_import=>reason-decimal_places ).
    cl_abap_unit_assert=>assert_equals( act = result-errors[ 3 ]-code
      exp = zcx_s4d401_import=>reason-number_range ).
    cl_abap_unit_assert=>assert_equals( act = lines( result-requests ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = result-requests[ 1 ]-amount
      exp = CONV zcl_s4d401_flight_import=>ty_amount( '99999890.00' ) ).
  ENDMETHOD.

  METHOD a14_invalid_mode.
    TRY.
        zcl_s4d401_flight_import=>import_lines(
          iv_decimal_mode = 'AUTO'
          it_lines = VALUE #( ( make_line( ) ) ) ).
        cl_abap_unit_assert=>fail( msg = 'Ein unbekannter Dezimalmodus muss abgelehnt werden.' ).
      CATCH zcx_s4d401_import INTO DATA(error).
        cl_abap_unit_assert=>assert_equals( act = error->code
          exp = zcx_s4d401_import=>reason-decimal_mode ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

