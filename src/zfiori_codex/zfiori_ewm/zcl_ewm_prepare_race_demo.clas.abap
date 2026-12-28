CLASS zcl_ewm_prepare_race_demo DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_ewm_prepare_race_demo IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    CONSTANTS warehouse TYPE zewm_bin-warehouse_id VALUE 'DEMO'.
    CONSTANTS unit TYPE zewm_stock-base_uom VALUE 'ST'.

    TYPES: BEGIN OF test_case,
             demand_uuid TYPE sysuuid_x16,
             source_bin  TYPE zewm_bin-bin_id,
           END OF test_case.

    DATA cases TYPE STANDARD TABLE OF test_case WITH EMPTY KEY.
    DATA product TYPE zewm_stock-product_id.
    DATA alternative_bin TYPE zewm_bin-bin_id.
    DATA seeded_at TYPE abp_creation_tstmpl.

    TRY.
        DATA(run_id) = cl_system_uuid=>create_uuid_c32_static( ).
        DATA(bin_suffix) = |{ run_id(8) }{ run_id+24(8) }|.
        product = |RACE-{ run_id }|.
        alternative_bin = |RB{ bin_suffix }|.
        cases = VALUE #(
          ( demand_uuid = cl_system_uuid=>create_uuid_x16_static( ) source_bin = |R1{ bin_suffix }| )
          ( demand_uuid = cl_system_uuid=>create_uuid_x16_static( ) source_bin = |R2{ bin_suffix }| ) ).
      CATCH cx_uuid_error INTO DATA(uuid_error).
        out->write( uuid_error->get_text( ) ).
        RETURN.
    ENDTRY.

    GET TIME STAMP FIELD seeded_at.
    DATA(seeded_by) = cl_abap_context_info=>get_user_technical_name( ).
    DATA bin_rows TYPE STANDARD TABLE OF zewm_bin WITH EMPTY KEY.
    DATA stock_rows TYPE STANDARD TABLE OF zewm_stock WITH EMPTY KEY.
    DATA demand_rows TYPE STANDARD TABLE OF zewm_demand WITH EMPTY KEY.
    DATA task_rows TYPE STANDARD TABLE OF zewm_task WITH EMPTY KEY.
    DATA shortage_rows TYPE STANDARD TABLE OF zewm_shortage WITH EMPTY KEY.

    APPEND VALUE #( warehouse_id = warehouse bin_id = alternative_bin
                    description = |Gemeinsamer Alternativplatz { alternative_bin }| ) TO bin_rows.
    APPEND VALUE #( warehouse_id = warehouse bin_id = alternative_bin product_id = product
                    base_uom = unit on_hand_qty = 3 reserved_qty = 0
                    local_last_changed_at = seeded_at ) TO stock_rows.

    " Jeder Quellplatz ist im Zustand nach einer Teilentnahme von 8 aus 10 ST.
    LOOP AT cases INTO DATA(current_case).
      APPEND VALUE #( warehouse_id = warehouse bin_id = current_case-source_bin
                      description = |Quellplatz { current_case-source_bin }| ) TO bin_rows.
      APPEND VALUE #( warehouse_id = warehouse bin_id = current_case-source_bin product_id = product
                      base_uom = unit on_hand_qty = 2 reserved_qty = 0 allocation_blocked = 'X'
                      local_last_changed_at = seeded_at ) TO stock_rows.
      APPEND VALUE #( demand_uuid = current_case-demand_uuid warehouse_id = warehouse product_id = product
                      base_uom = unit requested_qty = 10 status = 'SHORTAGE_OPEN'
                      local_last_changed_at = seeded_at ) TO demand_rows.
      APPEND VALUE #( demand_uuid = current_case-demand_uuid task_no = 1 source_bin_id = current_case-source_bin
                      base_uom = unit planned_qty = 10 confirmed_qty = 8 status = 'SHORT_PICK'
                      confirmed_by = seeded_by confirmed_at = seeded_at
                      local_last_changed_at = seeded_at ) TO task_rows.
      APPEND VALUE #( demand_uuid = current_case-demand_uuid source_task_no = 1
                      base_uom = unit shortage_qty = 2 reason_code = 'NOT_FOUND' status = 'OPEN'
                      followup_task_no = 0 local_last_changed_at = seeded_at ) TO shortage_rows.
    ENDLOOP.

    DATA insert_table TYPE string.
    TRY.
        insert_table = 'ZEWM_BIN'.
        INSERT zewm_bin FROM TABLE @bin_rows.
        insert_table = 'ZEWM_STOCK'.
        INSERT zewm_stock FROM TABLE @stock_rows.
        insert_table = 'ZEWM_DEMAND'.
        INSERT zewm_demand FROM TABLE @demand_rows.
        insert_table = 'ZEWM_TASK'.
        INSERT zewm_task FROM TABLE @task_rows.
        insert_table = 'ZEWM_SHORTAGE'.
        INSERT zewm_shortage FROM TABLE @shortage_rows.
      CATCH cx_sy_open_sql_db INTO DATA(db_error).
        ROLLBACK WORK.
        out->write( |Fehlgeschlagener INSERT in { insert_table } für Artikel { product }.| ).
        out->write( db_error->get_longtext( ) ).
        out->write( db_error->get_text( ) ).
        RETURN.
    ENDTRY.

    COMMIT WORK.

    out->write( |Paralleltest bereit. Artikel { product }, Lager { warehouse }| ).
    out->write( |Fall 1 am Quellplatz { cases[ 1 ]-source_bin }, Fehlmenge 2 ST| ).
    out->write( |Fall 2 am Quellplatz { cases[ 2 ]-source_bin }, Fehlmenge 2 ST| ).
    out->write( |Gemeinsamer Alternativplatz { alternative_bin }, verfügbar 3 ST| ).
  ENDMETHOD.
ENDCLASS.

