CLASS zcl_flight_analysis DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_oo_adt_classrun .
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_flight_analysis IMPLEMENTATION.




  METHOD if_oo_adt_classrun~main.

    " Strukturtyp für einen Verbindungsschlüssel
    TYPES: BEGIN OF ty_request,
             carrier_id    TYPE /dmo/connection-carrier_id,
             connection_id TYPE /dmo/connection-connection_id,
           END OF ty_request.

    " Strukturierte interne Tabelle
    DATA requests TYPE STANDARD TABLE OF ty_request
                  WITH EMPTY KEY.

    " Anforderungsliste
    requests = VALUE #(
      ( carrier_id = 'LH' connection_id = '0400' )
      ( carrier_id = 'LH' connection_id = '0401' )
      ( carrier_id = 'ZZ' connection_id = '9999' )
      ( carrier_id = 'AA' connection_id = '0017' )
      ( carrier_id = 'LH' connection_id = '0400' )
    ).

    out->write( requests ).


    DATA(request) = requests[ 1 ].

    SELECT SINGLE FROM /dmo/connection
      FIELDS carrier_id,
             connection_id,
             airport_from_id,
             airport_to_id
      WHERE carrier_id    = @request-carrier_id
        AND connection_id = @request-connection_id
      INTO @DATA(connection).

    IF sy-subrc = 0.
      out->write( connection ).
    ELSE.
      out->write( 'Flugverbindung nicht gefunden.' ).
    ENDIF.

    TYPES: BEGIN OF ty_result,
             carrier_id        TYPE /dmo/connection-carrier_id,
             connection_id     TYPE /dmo/connection-connection_id,
             carrier_name      TYPE string,
             airport_from_id   TYPE /dmo/connection-airport_from_id,
             airport_from_name TYPE string,
             airport_to_id     TYPE /dmo/connection-airport_to_id,
             airport_to_name   TYPE string,
           END OF ty_result.

    DATA results TYPE STANDARD TABLE OF ty_result WITH EMPTY KEY.
    DATA result  TYPE ty_result.

    TYPES: BEGIN OF ty_airport,
             airport_id   TYPE /dmo/airport_id,
             airport_name TYPE string,
           END OF ty_airport.

    DATA airports TYPE HASHED TABLE OF ty_airport
                  WITH UNIQUE KEY airport_id.

    SELECT FROM /DMO/I_Airport
      FIELDS AirportID AS airport_id,
             Name      AS airport_name
      INTO CORRESPONDING FIELDS OF TABLE @airports.

    DATA processed_requests TYPE HASHED TABLE OF ty_request
                            WITH UNIQUE KEY carrier_id connection_id.

    DELETE TABLE airports WITH TABLE KEY airport_id = 'SIN'.

    LOOP AT requests INTO DATA(current_request).

      INSERT current_request INTO TABLE processed_requests.

      IF sy-subrc = 4.
        out->write(
          |Doppelte Anforderung: { current_request-carrier_id } |
          && |{ current_request-connection_id }|
        ).
        CONTINUE.
      ENDIF.

      CLEAR result.

      SELECT SINGLE FROM /DMO/I_Connection
        FIELDS AirlineID          AS carrier_id,
               ConnectionID       AS connection_id,
               \_Airline-Name      AS carrier_name,
               DepartureAirport   AS airport_from_id,
               DestinationAirport AS airport_to_id
        WHERE AirlineID    = @current_request-carrier_id
          AND ConnectionID = @current_request-connection_id
        INTO CORRESPONDING FIELDS OF @result.

      IF sy-subrc <> 0.
        out->write(
          |Nicht gefunden: { current_request-carrier_id } |
          && |{ current_request-connection_id }|
        ).
        CONTINUE.
      ENDIF.

      " Name der Fluggesellschaft prüfen
      IF result-carrier_name IS INITIAL.
        result-carrier_name = 'Nicht verfügbar'.
      ENDIF.

      " Startflughafen
      READ TABLE airports INTO DATA(departure)
        WITH TABLE KEY airport_id = result-airport_from_id.

      IF sy-subrc = 0 AND departure-airport_name IS NOT INITIAL.
        result-airport_from_name = departure-airport_name.
      ELSE.
        result-airport_from_name = 'Nicht verfügbar'.
      ENDIF.

      " Zielflughafen
      READ TABLE airports INTO DATA(destination)
        WITH TABLE KEY airport_id = result-airport_to_id.

      IF sy-subrc = 0 AND destination-airport_name IS NOT INITIAL.
        result-airport_to_name = destination-airport_name.
      ELSE.
        result-airport_to_name = 'Nicht verfügbar'.
      ENDIF.

      APPEND result TO results.

    ENDLOOP.

    out->write( results ).



    DATA filter_from TYPE /dmo/airport_id VALUE 'SFO'.
    DATA filter_carrier TYPE /dmo/connection-carrier_id.

    DATA filtered_results LIKE results.

    LOOP AT results INTO DATA(filtered_result)
      WHERE airport_from_id = filter_from.

      IF filter_carrier IS NOT INITIAL
         AND filtered_result-carrier_id <> filter_carrier.
        CONTINUE.
      ENDIF.

      APPEND filtered_result TO filtered_results.

    ENDLOOP.

    " Nach Zielflughafen sortieren
    SORT filtered_results BY airport_to_id.

    out->write( |Abflughafen: { filter_from }| ).
    out->write( |Fluggesellschaft: { filter_carrier }| ).
    out->write( |Anzahl Treffer: { lines( filtered_results ) }| ).

    IF filtered_results IS INITIAL.
      out->write( 'Keine passenden Flugverbindungen gefunden.' ).
    ELSE.
      out->write( filtered_results ).
    ENDIF.


  ENDMETHOD.

ENDCLASS.
