CLASS zcl_s4d401_flight_seed DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_s4d401_flight_seed IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    DATA carriers TYPE STANDARD TABLE OF zs4d401_carr WITH EMPTY KEY.
    carriers = VALUE #(
      ( carrier_id = 'LH' carrier_name = 'Lufthansa' )
      ( carrier_id = 'SQ' carrier_name = 'Singapore Airlines' ) ).

    DATA airports TYPE STANDARD TABLE OF zs4d401_airp WITH EMPTY KEY.
    airports = VALUE #(
      ( airport_id = 'HAM' airport_name = 'Hamburg'          time_zone = 'CET' )
      ( airport_id = 'BER' airport_name = 'Berlin'           time_zone = 'CET' )
      ( airport_id = 'FRA' airport_name = 'Frankfurt'        time_zone = 'CET' )
      ( airport_id = 'SIN' airport_name = 'Singapore Changi' time_zone = 'UTC+8' )
      ( airport_id = 'QZZ' airport_name = ''                 time_zone = 'CET' ) ).

    DATA(input) = VALUE zcl_s4d401_flight_import=>ty_lines(
      ( `R-000001;LH;HAM;BER;STANDARD;1.250;10.02;EUR;20250301080000;20250301095900;119 Minuten` )
      ( `R-000002;LH;HAM;FRA;EXPRESS;2;20;EUR;20250301080000;20250301100000;120 Minuten` )
      ( `R-000003;LH;FRA;HAM;STANDARD;3;30;USD;20250301080000;20250301100100;121 Minuten` )
      ( `R-000004;LH;HAM;ZZZ;STANDARD;4;10;EUR;20250301090000;20250301100000;Fehlendes Ziel` )
      ( `R-000005;LH;QZZ;BER;EXPRESS;5;10;USD;20250301090000;20250301103000;Leerer Startname` )
      ( `R-000006;LH;BER;HAM;EXPRESS;6;10;EUR;20250301090000;20250301113000;Berlin Hamburg` )
      ( `R-000007;SQ;FRA;SIN;STANDARD;7;10;USD;20250301100000;20250301123000;Frankfurt Singapur` )
      ( `R-000008;SQ;SIN;FRA;EXPRESS;8;10;EUR;20250301100000;20250301120000;Singapur Frankfurt` )
      ( `R-000009;SQ;HAM;BER;STANDARD;9;10;EUR;20250301100000;20250301110000;Hamburg Berlin` )
      ( `R-000010;SQ;BER;HAM;EXPRESS;10;10;USD;20250301110000;20250301123000;Berlin Hamburg` )
      ( `R-000011;SQ;FRA;BER;STANDARD;11;10;EUR;20250301110000;20250301133000;Frankfurt Berlin` )
      ( `R-000012;SQ;BER;FRA;EXPRESS;12;10;USD;20250301110000;20250301125900;Berlin Frankfurt` ) ).

    TRY.
        DATA(imported) = zcl_s4d401_flight_import=>import_lines( it_lines = input ).
        IF imported-errors IS NOT INITIAL.
          LOOP AT imported-errors INTO DATA(error).
            out->write( |Zeile { error-line_number } – { error-message }| ).
          ENDLOOP.
          RETURN.
        ENDIF.

        DATA requests TYPE STANDARD TABLE OF zs4d401_req WITH EMPTY KEY.
        requests = VALUE #( FOR request IN imported-requests
          ( request_id    = request-request_id
            carrier_id    = request-carrier_id
            airport_from  = request-departure_airport
            airport_to    = request-arrival_airport
            service_level = request-service_level
            quantity      = request-quantity
            unit_price    = request-unit_price
            currency      = request-currency
            departure_utc = request-departure_utc
            arrival_utc   = request-arrival_utc
            description   = request-description ) ).

        MODIFY zs4d401_carr FROM TABLE @carriers.
        MODIFY zs4d401_airp FROM TABLE @airports.
        MODIFY zs4d401_req FROM TABLE @requests.
        COMMIT WORK.
        out->write( |Gespeichert: { lines( requests ) } Anfragen, { lines( carriers ) } Gesellschaften und { lines( airports ) } Flughäfen.| ).
      CATCH zcx_s4d401_import INTO DATA(config_error).
        out->write( config_error->get_text( ) ).
      CATCH cx_sy_open_sql_db INTO DATA(db_error).
        ROLLBACK WORK.
        out->write( db_error->get_text( ) ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

