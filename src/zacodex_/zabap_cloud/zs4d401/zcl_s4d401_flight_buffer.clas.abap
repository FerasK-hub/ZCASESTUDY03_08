CLASS zcl_s4d401_flight_buffer DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

    TYPES ty_carrier TYPE zs4d401_req-carrier_id.
    TYPES ty_request_id TYPE zs4d401_req-request_id.
    TYPES ty_airport TYPE zs4d401_req-airport_to.
    TYPES ty_currency TYPE zs4d401_req-currency.
    TYPES ty_service TYPE zs4d401_req-service_level.
    TYPES ty_rate_type TYPE c LENGTH 4.
    TYPES ty_money TYPE p LENGTH 13 DECIMALS 2.

    TYPES:
      BEGIN OF ty_row,
        request_id    TYPE ty_request_id,
        carrier_id    TYPE ty_carrier,
        airport_from  TYPE zs4d401_req-airport_from,
        airport_to    TYPE ty_airport,
        service_level TYPE ty_service,
        quantity      TYPE zs4d401_req-quantity,
        unit_price    TYPE zs4d401_req-unit_price,
        currency      TYPE ty_currency,
        departure_utc TYPE utclong,
        arrival_utc   TYPE utclong,
        description   TYPE zs4d401_req-description,
        reviewed      TYPE abap_bool,
      END OF ty_row,
      ty_rows         TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY,
      ty_indexed_rows TYPE HASHED TABLE OF ty_row WITH UNIQUE KEY request_id
        WITH NON-UNIQUE SORTED KEY by_carrier COMPONENTS carrier_id request_id
        WITH NON-UNIQUE SORTED KEY by_destination COMPONENTS airport_to request_id,
      BEGIN OF ty_valuation,
        request_id      TYPE ty_request_id,
        source_currency TYPE ty_currency,
        source_amount   TYPE ty_money,
        target_currency TYPE ty_currency,
        target_amount   TYPE ty_money,
        rate_date       TYPE d,
        rate_type       TYPE ty_rate_type,
        fx_status       TYPE c LENGTH 7,
      END OF ty_valuation,
      ty_valuations TYPE STANDARD TABLE OF ty_valuation WITH EMPTY KEY.

    "! Anzahl angeforderter Rohdaten-SELECTs dieser Instanz, einschließlich Reloads.
    DATA raw_read_count TYPE i READ-ONLY.

    "! Lädt einen Carrier beim ersten Zugriff und liefert dessen Zeilen nach RequestID.
    "! @parameter iv_carrier | Code der Fluggesellschaft.
    "! @parameter rt_rows | Alle gepufferten Zeilen für diese Gesellschaft.
    METHODS get_by_carrier
      IMPORTING iv_carrier     TYPE ty_carrier
      RETURNING VALUE(rt_rows) TYPE ty_rows.

    "! Sucht im geladenen Bestand mit dem mandantenintern vollständigen Schlüssel.
    "! @parameter iv_request_id | Eindeutige RequestID.
    "! @parameter rs_row | Kopie der Zeile oder initiale Struktur ohne Datenbankzugriff.
    METHODS find_loaded
      IMPORTING iv_request_id TYPE ty_request_id
      RETURNING VALUE(rs_row) TYPE ty_row.

    "! Lädt den Carrier ausdrücklich neu. Erhält reviewed für weiterhin vorhandene IDs.
    "! @parameter iv_carrier | Neu zu ladende Gesellschaft.
    METHODS refresh_carrier
      IMPORTING iv_carrier TYPE ty_carrier.

    "! Setzt reviewed für alle Zeilen eines Carriers über Feldsymbole.
    "! @parameter iv_carrier | Betroffene Gesellschaft.
    "! @parameter iv_reviewed | Neuer lokaler Status.
    "! @parameter rv_changed | Anzahl tatsächlich geänderter Zeilen.
    METHODS set_reviewed_for_carrier
      IMPORTING
                iv_carrier        TYPE ty_carrier
                iv_reviewed       TYPE abap_bool DEFAULT abap_true
      RETURNING VALUE(rv_changed) TYPE i.

    "! Liest beim ersten Zielzugriff einen vollständigen Abzug. Spätere Suchen nutzen den Zielschlüssel.
    "! @parameter iv_airport | Code des Zielflughafens.
    "! @parameter rt_rows | Passende Zeilen nach RequestID sortiert.
    METHODS get_by_destination
      IMPORTING iv_airport     TYPE ty_airport
      RETURNING VALUE(rt_rows) TYPE ty_rows.

    "! Filtert eine Ergebnisliste auf eine Serviceklasse.
    "! @parameter it_rows | Ausgangsliste.
    "! @parameter iv_service | Gewünschter ServiceLevel.
    "! @parameter rt_rows | Passende Zeilen in Eingabereihenfolge.
    CLASS-METHODS filter_service
      IMPORTING
                it_rows        TYPE ty_rows
                iv_service     TYPE ty_service
      RETURNING VALUE(rt_rows) TYPE ty_rows.

    "! Addiert die Menge der übergebenen Zeilen.
    "! @parameter it_rows | Zu summierende Liste.
    "! @parameter rv_total | Mengensumme.
    CLASS-METHODS total_quantity
      IMPORTING it_rows         TYPE ty_rows
      RETURNING VALUE(rv_total) TYPE decfloat34.

    "! Bewertet gepufferte Rohdaten für die übergebene Zielwährung, den Stichtag und Kurstyp.
    "! @parameter iv_carrier | Gesellschaft, deren gepufferte Zeilen bewertet werden.
    "! @parameter iv_target_currency | Zielwährung der Übung, EUR oder USD.
    "! @parameter iv_rate_date | Expliziter Kursstichtag.
    "! @parameter iv_rate_type | Zu verwendender SAP-Kurstyp.
    "! @parameter rt_values | Bewertungen. NO_RATE kennzeichnet einen fehlenden Zielbetrag.
    METHODS value_by_carrier
      IMPORTING
                iv_carrier         TYPE ty_carrier
                iv_target_currency TYPE ty_currency
                iv_rate_date       TYPE d
                iv_rate_type       TYPE ty_rate_type DEFAULT 'M'
      RETURNING VALUE(rt_values)   TYPE ty_valuations.

  PRIVATE SECTION.
    TYPES ty_carrier_range TYPE RANGE OF ty_carrier.
    DATA rows TYPE ty_indexed_rows.
    DATA loaded_carriers TYPE HASHED TABLE OF ty_carrier WITH UNIQUE KEY table_line.
    DATA all_loaded TYPE abap_bool.

    METHODS ensure_carrier IMPORTING iv_carrier TYPE ty_carrier.
    METHODS read_from_db
      IMPORTING it_carriers    TYPE ty_carrier_range OPTIONAL
      RETURNING VALUE(rt_rows) TYPE ty_rows.
ENDCLASS.

CLASS zcl_s4d401_flight_buffer IMPLEMENTATION.
  METHOD read_from_db.
    raw_read_count += 1.
    SELECT FROM zs4d401_req
      FIELDS request_id, carrier_id, airport_from, airport_to, service_level,
             quantity, unit_price, currency, departure_utc, arrival_utc, description
      WHERE carrier_id IN @it_carriers
      INTO CORRESPONDING FIELDS OF TABLE @rt_rows.
  ENDMETHOD.

  METHOD ensure_carrier.
    IF all_loaded = abap_false AND NOT line_exists( loaded_carriers[ table_line = iv_carrier ] ).
      refresh_carrier( iv_carrier ).
    ENDIF.
  ENDMETHOD.

  METHOD refresh_carrier.
    DATA(fresh) = read_from_db( VALUE #( ( sign = 'I' option = 'EQ' low = iv_carrier ) ) ).

    LOOP AT fresh ASSIGNING FIELD-SYMBOL(<fresh>).
      READ TABLE rows ASSIGNING FIELD-SYMBOL(<old>)
        WITH TABLE KEY request_id = <fresh>-request_id.
      IF sy-subrc = 0.
        <fresh>-reviewed = <old>-reviewed.
        IF <old>-carrier_id <> iv_carrier.
          DELETE TABLE rows WITH TABLE KEY request_id = <fresh>-request_id.
        ENDIF.
      ENDIF.
    ENDLOOP.

    DELETE rows USING KEY by_carrier WHERE carrier_id = iv_carrier.
    INSERT LINES OF fresh INTO TABLE rows.
    INSERT iv_carrier INTO TABLE loaded_carriers.
  ENDMETHOD.

  METHOD get_by_carrier.
    ensure_carrier( iv_carrier ).
    rt_rows = FILTER ty_rows( rows USING KEY by_carrier WHERE carrier_id = iv_carrier ).
  ENDMETHOD.

  METHOD find_loaded.
    READ TABLE rows INTO rs_row WITH TABLE KEY request_id = iv_request_id.
  ENDMETHOD.

  METHOD set_reviewed_for_carrier.
    ensure_carrier( iv_carrier ).
    LOOP AT rows ASSIGNING FIELD-SYMBOL(<row>) USING KEY by_carrier
         WHERE carrier_id = iv_carrier.
      IF <row>-reviewed <> iv_reviewed.
        <row>-reviewed = iv_reviewed.
        rv_changed += 1.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_by_destination.
    IF all_loaded = abap_false.
      DATA(fresh) = read_from_db( ).
      LOOP AT fresh ASSIGNING FIELD-SYMBOL(<fresh>).
        READ TABLE rows ASSIGNING FIELD-SYMBOL(<old>)
          WITH TABLE KEY request_id = <fresh>-request_id.
        IF sy-subrc = 0.
          <fresh>-reviewed = <old>-reviewed.
        ENDIF.
      ENDLOOP.
      rows = fresh.
      all_loaded = abap_true.
    ENDIF.
    rt_rows = FILTER ty_rows( rows USING KEY by_destination WHERE airport_to = iv_airport ).
  ENDMETHOD.

  METHOD filter_service.
    rt_rows = VALUE #( FOR row IN it_rows WHERE ( service_level = iv_service ) ( row ) ).
  ENDMETHOD.

  METHOD total_quantity.
    rv_total = REDUCE decfloat34( INIT total = CONV decfloat34( 0 )
                                    FOR row IN it_rows
                                    NEXT total += row-quantity ).
  ENDMETHOD.

  METHOD value_by_carrier.
    TYPES: BEGIN OF ty_source_value,
             request_id      TYPE ty_request_id,
             source_currency TYPE ty_currency,
             source_amount   TYPE ty_money,
           END OF ty_source_value.
    DATA amounts TYPE STANDARD TABLE OF ty_source_value WITH EMPTY KEY.

    DATA(carrier_rows) = get_by_carrier( iv_carrier ).
    IF carrier_rows IS INITIAL.
      RETURN.
    ENDIF.

    amounts = VALUE #( FOR row IN carrier_rows
      ( request_id      = row-request_id
        source_currency = row-currency
        source_amount   = round(
          val  = CONV decfloat34( row-quantity ) * CONV decfloat34( row-unit_price )
          dec  = 2
          mode = cl_abap_math=>round_half_up ) ) ).

    WITH +converted AS (
      SELECT FROM @amounts AS a
        FIELDS a~request_id, a~source_currency, a~source_amount,
               CASE WHEN a~source_currency = @iv_target_currency
                 THEN a~source_amount
                 ELSE CAST( currency_conversion(
                   amount             = a~source_amount,
                   source_currency    = a~source_currency,
                   target_currency    = @iv_target_currency,
                   exchange_rate_date = @iv_rate_date,
                   exchange_rate_type = @iv_rate_type,
                   on_error           = @sql_currency_conversion=>c_on_error-set_to_null )
                   AS DEC( 25,2 ) )
               END AS target_amount
    )
    SELECT FROM +converted AS c
      FIELDS c~request_id, c~source_currency, c~source_amount, c~target_amount,
             @iv_target_currency AS target_currency,
             @iv_rate_date AS rate_date, @iv_rate_type AS rate_type,
             CASE WHEN c~target_amount IS NULL THEN 'NO_RATE'
                  ELSE 'OK'
             END AS fx_status
      ORDER BY c~request_id
      INTO CORRESPONDING FIELDS OF TABLE @rt_values ##ITAB_DB_SELECT.
  ENDMETHOD.

  METHOD if_oo_adt_classrun~main.
    DATA(buffer) = NEW zcl_s4d401_flight_buffer( ).

    DATA(lh) = buffer->get_by_carrier( 'LH' ).
    DATA(sq) = buffer->get_by_carrier( 'SQ' ).
    DATA(lh_again) = buffer->get_by_carrier( 'LH' ).
    out->write( |LH / SQ / LH: { lines( lh ) } / { lines( sq ) } / { lines( lh_again ) } Zeilen, { buffer->raw_read_count } Rohdaten-Lesezugriffe.| ).

    DATA(empty) = buffer->get_by_carrier( 'QQQ' ).
    empty = buffer->get_by_carrier( 'QQQ' ).
    out->write( |QQQ zweimal: { lines( empty ) } Zeilen, insgesamt { buffer->raw_read_count } Rohdaten-Lesezugriffe.| ).

    DATA(reviewed_count) = buffer->set_reviewed_for_carrier( 'LH' ).
    out->write( |LH als geprüft markiert: { reviewed_count } Zeilen.| ).
    out->write( data = buffer->find_loaded( 'R-000001' ) name = `Einzelzugriff` ).

    DATA(express) = filter_service( it_rows = lh iv_service = 'EXPRESS' ).
    out->write( data = total_quantity( express ) name = `Menge LH EXPRESS` ).

    DATA(berlin) = buffer->get_by_destination( 'BER' ).
    out->write( data = berlin name = `Alle Anfragen mit Ziel BER` ).
    out->write( |Nach der Zielsuche: { buffer->raw_read_count } Rohdaten-Lesezugriffe.| ).

    DATA(berlin_again) = buffer->get_by_destination( 'BER' ).
    DATA(frankfurt) = buffer->get_by_destination( 'FRA' ).

    out->write( |BER erneut: { lines( berlin_again ) } Treffer| ).
    out->write( |FRA: { lines( frankfurt ) } Treffer| ).
    out->write( |Rohdaten-SELECTs: { buffer->raw_read_count }| ).

    out->write( data = buffer->value_by_carrier( iv_carrier = 'LH'
                       iv_target_currency = 'EUR' iv_rate_date = '20250301' )
                name = `LH in EUR zum 01.03.2025` ).
    out->write( data = buffer->value_by_carrier( iv_carrier = 'LH'
                       iv_target_currency = 'USD' iv_rate_date = '20250302' )
                name = `LH in USD zum 02.03.2025` ).
    out->write( |Nach beiden Bewertungen: { buffer->raw_read_count } Rohdaten-Lesezugriffe.| ).
  ENDMETHOD.
ENDCLASS.

