CLASS zcl_ppm_load_demo DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    CONSTANTS plan_date      TYPE d                    VALUE '20270112'.
    CONSTANTS plan_time_zone TYPE zppm_plan-time_zone  VALUE 'CET'.
    CONSTANTS milling        TYPE zppm_machine-capability_code VALUE 'MILL'.

    CLASS-METHODS to_utc
      IMPORTING local_time TYPE t
      RETURNING VALUE(timestamp) TYPE utclong
      RAISING cx_sy_conversion_no_date_time.
ENDCLASS.

CLASS zcl_ppm_load_demo IMPLEMENTATION.
  METHOD to_utc.
    CONVERT DATE plan_date TIME local_time TIME ZONE plan_time_zone
      INTO UTCLONG timestamp.
  ENDMETHOD.

  METHOD if_oo_adt_classrun~main.
    TYPES: BEGIN OF ty_order_seed,
             order_uuid   TYPE zppm_order-order_uuid,
             order_no     TYPE zppm_order-order_no,
             priority     TYPE zppm_order-priority,
             machine_id   TYPE zppm_machine-machine_id,
             start_time   TYPE t,
             duration_min TYPE zppm_order-duration_min,
             due_time     TYPE t,
           END OF ty_order_seed.

    DATA plans    TYPE STANDARD TABLE OF zppm_plan WITH EMPTY KEY.
    DATA machines TYPE STANDARD TABLE OF zppm_machine WITH EMPTY KEY.
    DATA orders   TYPE STANDARD TABLE OF zppm_order WITH EMPTY KEY.
    DATA seeds    TYPE STANDARD TABLE OF ty_order_seed WITH EMPTY KEY.

    plans = VALUE #( ( plan_date   = plan_date
                       time_zone   = plan_time_zone
                       shift_start = '080000'
                       shift_end   = '160000' ) ).

    machines = VALUE #(
      ( machine_id = 'M01' machine_name = 'Fräsmaschine M01'
        capability_code = milling is_active = abap_true )
      ( machine_id = 'M02' machine_name = 'Fräsmaschine M02'
        capability_code = milling is_active = abap_true ) ).

    seeds = VALUE #(
      ( order_uuid = 'C5C980B56D7E4B06A59C000000000100' order_no = 'FA-100'
        priority = 'N' machine_id = 'M01' start_time = '080000' duration_min = 60 due_time = '090000' )
      ( order_uuid = 'C5C980B56D7E4B06A59C000000000101' order_no = 'FA-101'
        priority = 'H' machine_id = 'M01' start_time = '090000' duration_min = 90 due_time = '113000' )
      ( order_uuid = 'C5C980B56D7E4B06A59C000000000102' order_no = 'FA-102'
        priority = 'N' machine_id = 'M01' start_time = '103000' duration_min = 60 due_time = '114500' )
      ( order_uuid = 'C5C980B56D7E4B06A59C000000000103' order_no = 'FA-103'
        priority = 'N' machine_id = 'M02' start_time = '090000' duration_min = 60 due_time = '100000' ) ).

    DATA changed_at TYPE zppm_order-local_last_changed_at.
    GET TIME STAMP FIELD changed_at.

    TRY.
        LOOP AT seeds INTO DATA(seed).
          DATA(start_at) = to_utc( seed-start_time ).
          DATA(end_at) = utclong_add( val = start_at minutes = seed-duration_min ).

          APPEND VALUE #(
            plan_date             = plan_date
            order_uuid            = seed-order_uuid
            order_no              = seed-order_no
            priority              = seed-priority
            required_capability   = milling
            duration_min          = seed-duration_min
            due_at                = to_utc( seed-due_time )
            original_machine_id   = seed-machine_id
            original_start_at     = start_at
            original_end_at       = end_at
            planned_machine_id    = seed-machine_id
            planned_start_at      = start_at
            planned_end_at        = end_at
            local_last_changed_at = changed_at ) TO orders.
        ENDLOOP.
      CATCH cx_sy_conversion_no_date_time INTO DATA(time_error).
        out->write( |Fehler beim Umrechnen der Demouhrzeiten mit SAP-Zeitzone { plan_time_zone }.| ).
        out->write( time_error->get_text( ) ).
        RETURN.
    ENDTRY.

    TRY.
        INSERT zppm_plan FROM TABLE @plans ACCEPTING DUPLICATE KEYS.
        DATA(inserted_plans) = sy-dbcnt.

        INSERT zppm_machine FROM TABLE @machines ACCEPTING DUPLICATE KEYS.
        DATA(inserted_machines) = sy-dbcnt.

        INSERT zppm_order FROM TABLE @orders ACCEPTING DUPLICATE KEYS.
        DATA(inserted_orders) = sy-dbcnt.

        COMMIT WORK.
      CATCH cx_sy_open_sql_db INTO DATA(db_error).
        ROLLBACK WORK.
        out->write( `Das Laden der PPM-Demodaten ist fehlgeschlagen.` ).
        out->write( db_error->get_text( ) ).
        RETURN.
    ENDTRY.

    out->write( |PPM-Demodaten für { plan_date DATE = ISO }.| ).
    out->write( |Neu angelegt wurden { inserted_plans } Tagesplan, { inserted_machines } Maschinen und { inserted_orders } Aufträge.| ).
  ENDMETHOD.
ENDCLASS.

