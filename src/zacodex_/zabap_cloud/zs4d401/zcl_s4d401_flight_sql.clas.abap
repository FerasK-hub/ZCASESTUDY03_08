CLASS zcl_s4d401_flight_sql DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

    TYPES ty_carrier TYPE c LENGTH 3.
    TYPES ty_currency TYPE c LENGTH 5.
    TYPES ty_rate_type TYPE c LENGTH 4.
    TYPES ty_service TYPE c LENGTH 8.
    TYPES ty_flight_class TYPE c LENGTH 5.
    TYPES ty_money TYPE p LENGTH 13 DECIMALS 2.
    TYPES ty_quantity_sum TYPE p LENGTH 13 DECIMALS 3.
    TYPES ty_minutes TYPE p LENGTH 13 DECIMALS 3.
    TYPES ty_seconds TYPE p LENGTH 15 DECIMALS 7.
    TYPES ty_carrier_range TYPE RANGE OF ty_carrier.
    TYPES ty_departure_range TYPE RANGE OF utclong.

    CONSTANTS demo_rate_date TYPE d VALUE '20250301'.
    CONSTANTS missing_rate_date TYPE d VALUE '19000101'.
    CONSTANTS demo_rate_type TYPE ty_rate_type VALUE 'M'.
    CONSTANTS missing_rate_type TYPE ty_rate_type VALUE 'M'.

    TYPES:
      BEGIN OF ty_options,
        target_currency TYPE ty_currency,
        rate_date       TYPE d,
        rate_type       TYPE ty_rate_type,
        carriers        TYPE ty_carrier_range,
        departures      TYPE ty_departure_range,
        min_group_size  TYPE i,
        by_service      TYPE abap_bool,
      END OF ty_options,
      BEGIN OF ty_detail,
        request_id      TYPE zs4d401_req-request_id,
        carrier_id      TYPE ty_carrier,
        carrier_name    TYPE zs4d401_carr-carrier_name,
        airport_from    TYPE zs4d401_req-airport_from,
        from_name       TYPE zs4d401_airp-airport_name,
        from_time_zone  TYPE zs4d401_airp-time_zone,
        from_status     TYPE c LENGTH 10,
        airport_to      TYPE zs4d401_req-airport_to,
        to_name         TYPE zs4d401_airp-airport_name,
        to_time_zone    TYPE zs4d401_airp-time_zone,
        to_status       TYPE c LENGTH 10,
        service_level   TYPE ty_service,
        quantity        TYPE zs4d401_req-quantity,
        unit_price      TYPE zs4d401_req-unit_price,
        source_currency TYPE ty_currency,
        departure_utc   TYPE utclong,
        arrival_utc     TYPE utclong,
        description     TYPE zs4d401_req-description,
        duration_seconds TYPE ty_seconds,
        duration_minutes TYPE ty_minutes,
        flight_class    TYPE ty_flight_class,
        display_text    TYPE c LENGTH 50,
        source_amount   TYPE ty_money,
        target_currency TYPE ty_currency,
        target_amount   TYPE ty_money,
        fx_status       TYPE c LENGTH 7,
      END OF ty_detail,
      ty_details TYPE STANDARD TABLE OF ty_detail WITH EMPTY KEY,
      BEGIN OF ty_group,
        carrier_id         TYPE ty_carrier,
        flight_class       TYPE ty_flight_class,
        service_group      TYPE ty_service,
        request_count      TYPE i,
        total_quantity     TYPE ty_quantity_sum,
        target_currency    TYPE ty_currency,
        target_sum         TYPE ty_money,
        converted_count    TYPE i,
        missing_rate_count TYPE i,
        avg_minutes        TYPE ty_minutes,
      END OF ty_group,
      ty_groups TYPE STANDARD TABLE OF ty_group WITH EMPTY KEY.

    "! Gibt die gefilterten Detailzeilen inklusive Stammdaten- und Kursstatus zurück.
    "! @parameter is_options | Währung, Kursstichtag, Kurstyp und Filter auf Einzelzeilen.
    "! @parameter rt_details | Zeilen in sortierter Reihenfolge. NO_RATE markiert einen fehlenden Zielbetrag.
    CLASS-METHODS read_details
      IMPORTING is_options TYPE ty_options
      RETURNING VALUE(rt_details) TYPE ty_details.

    "! Gruppiert und aggregiert auf der Datenbank.
    "! @parameter is_options | Währung, Stichtag, Filter, Mindestanzahl und optionale Service-Gruppierung.
    "! @parameter rt_groups | Gruppen nach Anzahl absteigend und anschließend nach vollständigem Gruppenschlüssel.
    CLASS-METHODS read_summary
      IMPORTING is_options TYPE ty_options
      RETURNING VALUE(rt_groups) TYPE ty_groups.

    "! Kontrollrechnung für kleine Mengen. Gruppierung und Aggregation erfolgen in ABAP.
    "! @parameter is_options | Dieselben Laufparameter wie für read_summary.
    "! @parameter rt_groups | Fachlich vergleichbare Gruppen in derselben Sortierung.
    CLASS-METHODS read_reference
      IMPORTING is_options TYPE ty_options
      RETURNING VALUE(rt_groups) TYPE ty_groups.

  PRIVATE SECTION.
    CONSTANTS long_seconds TYPE i VALUE 7200.
    CONSTANTS seconds_per_minute TYPE i VALUE 60.
    CONSTANTS demo_mode TYPE c LENGTH 3 VALUE 'ALL'.
ENDCLASS.

CLASS zcl_s4d401_flight_sql IMPLEMENTATION.
  METHOD read_details.
    DATA empty_name TYPE zs4d401_airp-airport_name.

    WITH
      +facts AS (
        SELECT FROM zs4d401_req AS r
          LEFT OUTER JOIN zs4d401_carr AS c ON c~carrier_id = r~carrier_id
          LEFT OUTER JOIN zs4d401_airp AS src ON src~airport_id = r~airport_from
          LEFT OUTER JOIN zs4d401_airp AS dst ON dst~airport_id = r~airport_to
          FIELDS r~request_id, r~carrier_id, c~carrier_name,
                 r~airport_from, src~airport_name AS from_name, src~time_zone AS from_time_zone,
                 CASE
                   WHEN src~airport_id IS NULL THEN 'MISSING'
                   WHEN src~airport_name = @empty_name THEN 'EMPTY_NAME'
                   ELSE 'OK'
                 END AS from_status,
                 r~airport_to, dst~airport_name AS to_name, dst~time_zone AS to_time_zone,
                 CASE
                   WHEN dst~airport_id IS NULL THEN 'MISSING'
                   WHEN dst~airport_name = @empty_name THEN 'EMPTY_NAME'
                   ELSE 'OK'
                 END AS to_status,
                 r~service_level, r~quantity, r~unit_price, r~currency AS source_currency,
                 r~departure_utc, r~arrival_utc, r~description,
                 concat_with_space(
                   concat_with_space( r~carrier_id, r~airport_from, 1 ),
                   concat_with_space( '->', r~airport_to, 1 ), 1 ) AS display_text,
                 utcl_seconds_between( r~departure_utc, r~arrival_utc ) AS duration_seconds,
                 cast( round( r~quantity * cast( r~unit_price AS DEC( 7,2 ) ), 2 )
                       AS DEC( 23,2 ) ) AS source_amount
          WHERE r~carrier_id IN @is_options-carriers
            AND r~departure_utc IN @is_options-departures
      ),
      +rated AS (
        SELECT FROM +facts AS f
          FIELDS f~*,
                 CASE WHEN f~source_currency = @is_options-target_currency
                   THEN f~source_amount
                   ELSE cast( currency_conversion(
                     amount             = f~source_amount,
                     source_currency    = f~source_currency,
                     target_currency    = @is_options-target_currency,
                     exchange_rate_date = @is_options-rate_date,
                     exchange_rate_type = @is_options-rate_type,
                     on_error           = @sql_currency_conversion=>c_on_error-set_to_null )
                     AS DEC( 23,2 ) )
                 END AS target_amount
      )
      SELECT FROM +rated AS r
        FIELDS r~*,
               division( r~duration_seconds, @seconds_per_minute, 3 ) AS duration_minutes,
               CASE WHEN r~duration_seconds >= @long_seconds THEN 'LONG'
                    ELSE 'SHORT'
               END AS flight_class,
               @is_options-target_currency AS target_currency,
               CASE WHEN r~target_amount IS NULL THEN 'NO_RATE'
                    ELSE 'OK'
               END AS fx_status
        ORDER BY r~departure_utc ASCENDING, r~request_id ASCENDING
        INTO CORRESPONDING FIELDS OF TABLE @rt_details.
  ENDMETHOD.

  METHOD read_summary.
    WITH
      +facts AS (
        SELECT FROM zs4d401_req AS r
          FIELDS r~carrier_id, r~quantity, r~currency,
                 CASE @is_options-by_service
                   WHEN 'X' THEN r~service_level
                   ELSE 'ALL'
                 END AS service_group,
                 utcl_seconds_between( r~departure_utc, r~arrival_utc ) AS duration_seconds,
                 cast( round( r~quantity * cast( r~unit_price AS DEC( 7,2 ) ), 2 )
                       AS DEC( 23,2 ) ) AS source_amount
          WHERE r~carrier_id IN @is_options-carriers
            AND r~departure_utc IN @is_options-departures
      ),
      +rated AS (
        SELECT FROM +facts AS f
          FIELDS f~carrier_id, f~service_group, f~quantity, f~duration_seconds,
                 CASE WHEN f~duration_seconds >= @long_seconds THEN 'LONG'
                      ELSE 'SHORT'
                 END AS flight_class,
                 CASE WHEN f~currency = @is_options-target_currency
                   THEN f~source_amount
                   ELSE cast( currency_conversion(
                     amount             = f~source_amount,
                     source_currency    = f~currency,
                     target_currency    = @is_options-target_currency,
                     exchange_rate_date = @is_options-rate_date,
                     exchange_rate_type = @is_options-rate_type,
                     on_error           = @sql_currency_conversion=>c_on_error-set_to_null )
                     AS DEC( 23,2 ) )
                 END AS target_amount
      ),
      +grouped AS (
        SELECT FROM +rated AS r
          FIELDS r~carrier_id, r~flight_class, r~service_group,
                 count( * ) AS request_count,
                 sum( cast( r~quantity AS DEC( 25,3 ) ) ) AS total_quantity,
                 sum( cast( r~target_amount AS DEC( 25,2 ) ) ) AS target_sum,
                 count( r~target_amount ) AS converted_count,
                 count( * ) - count( r~target_amount ) AS missing_rate_count,
                 sum( cast( r~duration_seconds AS DEC( 29,7 ) ) ) AS total_seconds
          GROUP BY r~carrier_id, r~flight_class, r~service_group
          HAVING count( * ) >= @is_options-min_group_size
      )
      SELECT FROM +grouped AS g
        FIELDS g~carrier_id, g~flight_class, g~service_group, g~request_count,
               g~total_quantity, @is_options-target_currency AS target_currency,
               g~target_sum, g~converted_count, g~missing_rate_count,
               division( g~total_seconds,
                         cast( g~request_count AS DEC( 10,0 ) ) * @seconds_per_minute, 3 ) AS avg_minutes
        ORDER BY g~request_count DESCENDING, g~carrier_id ASCENDING,
                 g~flight_class ASCENDING, g~service_group ASCENDING
        INTO CORRESPONDING FIELDS OF TABLE @rt_groups.
  ENDMETHOD.

  METHOD read_reference.
    DATA(details) = read_details( is_options ).

    LOOP AT details INTO DATA(detail)
         GROUP BY ( carrier_id   = detail-carrier_id
                    flight_class = COND ty_flight_class(
                      WHEN utclong_diff( high = detail-arrival_utc
                                         low = detail-departure_utc ) >= long_seconds
                      THEN 'LONG' ELSE 'SHORT' )
                    service_group = COND ty_service(
                      WHEN is_options-by_service = abap_true THEN detail-service_level
                      ELSE 'ALL' ) )
         INTO DATA(group_key).

      DATA(group) = VALUE ty_group( carrier_id      = group_key-carrier_id
                                    flight_class    = group_key-flight_class
                                    service_group   = group_key-service_group
                                    target_currency = is_options-target_currency ).
      DATA(total_seconds) = CONV decfloat34( 0 ).
      LOOP AT GROUP group_key INTO DATA(member).
        group-request_count += 1.
        group-total_quantity += member-quantity.
        IF member-fx_status = 'OK'.
          group-target_sum += member-target_amount.
          group-converted_count += 1.
        ELSE.
          group-missing_rate_count += 1.
        ENDIF.
        total_seconds += utclong_diff( high = member-arrival_utc low = member-departure_utc ).
      ENDLOOP.

      IF group-request_count >= is_options-min_group_size.
        group-avg_minutes = round(
          val  = total_seconds / ( group-request_count * seconds_per_minute )
          dec  = 3
          mode = cl_abap_math=>round_half_up ).
        APPEND group TO rt_groups.
      ENDIF.
    ENDLOOP.

    SORT rt_groups BY request_count DESCENDING carrier_id flight_class service_group.
  ENDMETHOD.

  METHOD if_oo_adt_classrun~main.
    DATA(options) = VALUE ty_options( target_currency = 'EUR'
                                      rate_date       = demo_rate_date
                                      rate_type       = demo_rate_type
                                      min_group_size  = 1 ).

    CASE demo_mode.
      WHEN 'SQL'.
        out->write( data = read_summary( options ) name = `SQL-Auswertung` ).
      WHEN 'REF'.
        out->write( data = read_reference( options ) name = `ABAP-Referenz` ).
      WHEN OTHERS.
        DATA(details) = read_details( options ).
        DATA(groups) = read_summary( options ).
        DATA(reference) = read_reference( options ).
        out->write( |Zielwährung { options-target_currency }, Stichtag { options-rate_date DATE = ISO }, Kurstyp { options-rate_type }| ).
        out->write( data = details name = `Details mit Airport- und Kursstatus` ).
        out->write( data = groups name = `Gruppen nach Gesellschaft und Flugklasse` ).
        out->write( data = xsdbool( groups = reference ) name = `SQL und ABAP-Referenz identisch` ).
        out->write( data = REDUCE i( INIT missing = 0 FOR row IN groups
                                    NEXT missing = missing + row-missing_rate_count )
                    name = `Anzahl nicht umgerechneter Anfragen` ).

        DATA(service_options) = options.
        service_options-by_service = abap_true.
        out->write( data = read_summary( service_options ) name = `Gruppen zusätzlich nach ServiceLevel` ).

        DATA(missing_options) = options.
        missing_options-rate_date = missing_rate_date.
        missing_options-rate_type = missing_rate_type.
        out->write( data = read_summary( missing_options ) name = `Gruppen am Stichtag für fehlende Kurse` ).
    ENDCASE.
  ENDMETHOD.
ENDCLASS.

