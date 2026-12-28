CLASS zcl_ewm_demo_10_8_2 DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

    TYPES: BEGIN OF demo_keys,
             demand_uuid TYPE sysuuid_x16,
             warehouse   TYPE zewm_stock-warehouse_id,
             product     TYPE zewm_stock-product_id,
             source_bin  TYPE zewm_bin-bin_id,
             alt_bin     TYPE zewm_bin-bin_id,
           END OF demo_keys.

    CLASS-METHODS create_fixture
      IMPORTING out TYPE REF TO if_oo_adt_classrun_out OPTIONAL
      RETURNING VALUE(demo) TYPE demo_keys
      RAISING cx_uuid_error cx_sy_open_sql_db.

  PRIVATE SECTION.
    CONSTANTS start_qty      TYPE zewm_demand-requested_qty VALUE '10'.
    CONSTANTS first_pick_qty TYPE zewm_task-confirmed_qty   VALUE '8'.
    CONSTANTS remainder_qty TYPE zewm_task-confirmed_qty   VALUE '2'.
    CONSTANTS unit TYPE zewm_stock-base_uom VALUE 'ST'.
    CONSTANTS short_reason TYPE zewm_shortage-reason_code VALUE 'NOT_FOUND'.

    TYPES: BEGIN OF snapshot,
             demand_status TYPE zewm_demand-status,
             task_count    TYPE i,
             shortage_count TYPE i,
             first_task    TYPE zewm_task,
             followup_task TYPE zewm_task,
             shortage      TYPE zewm_shortage,
             source_stock  TYPE zewm_stock,
             alt_stock     TYPE zewm_stock,
           END OF snapshot.

    TYPES action_failures TYPE RESPONSE FOR FAILED EARLY zr_ewm_demand.
    TYPES action_messages TYPE RESPONSE FOR REPORTED EARLY zr_ewm_demand.

    METHODS read_snapshot
      IMPORTING demo TYPE demo_keys
      RETURNING VALUE(state) TYPE snapshot.

    METHODS confirm_pick
      IMPORTING demo TYPE demo_keys
                task_no TYPE zewm_task-task_no
                confirmed_qty TYPE zewm_task-confirmed_qty
                reason TYPE zewm_shortage-reason_code OPTIONAL
                out TYPE REF TO if_oo_adt_classrun_out
      RETURNING VALUE(saved) TYPE abap_bool.

    METHODS save_action
      IMPORTING step TYPE string
                result_count TYPE i
                action_failed TYPE action_failures
                action_reported TYPE action_messages
                out TYPE REF TO if_oo_adt_classrun_out
      RETURNING VALUE(saved) TYPE abap_bool.
ENDCLASS.

CLASS zcl_ewm_demo_10_8_2 IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    TRY.
        DATA(demo) = create_fixture( out = out ).
      CATCH cx_uuid_error cx_sy_open_sql_db INTO DATA(seed_error).
        out->write( |FEHLER beim Anlegen der Demodaten – { seed_error->get_text( ) }| ).
        RETURN.
    ENDTRY.

    out->write( |Bedarf { demo-demand_uuid } / Artikel { demo-product }| ).
    out->write( |Lager { demo-warehouse }, Quellplatz { demo-source_bin }, Alternativplatz { demo-alt_bin }| ).
    out->write( |Start – { start_qty } { unit } am Quellplatz reserviert, { remainder_qty } { unit } am Alternativplatz frei.| ).

    IF confirm_pick( demo          = demo
                     task_no       = 1
                     confirmed_qty = first_pick_qty
                     reason        = short_reason
                     out           = out ) = abap_false.
      RETURN.
    ENDIF.

    DATA(state) = read_snapshot( demo ).
    IF state-demand_status <> 'SHORTAGE_OPEN' OR state-task_count <> 1 OR state-shortage_count <> 1
       OR state-first_task-status <> 'SHORT_PICK' OR state-first_task-confirmed_qty <> first_pick_qty
       OR state-shortage-status <> 'OPEN' OR state-shortage-shortage_qty <> remainder_qty
       OR state-shortage-followup_task_no <> 0 OR state-shortage-reason_code <> short_reason
       OR state-source_stock-on_hand_qty <> remainder_qty OR state-source_stock-reserved_qty <> 0
       OR state-source_stock-allocation_blocked <> 'X'.
      out->write( 'FEHLER – Unerwarteter Zustand nach der Teilentnahme.' ).
      out->write( state ).
      RETURN.
    ENDIF.
    out->write( |1 OK – { first_pick_qty } { unit } entnommen, Fehlmengenfall über { remainder_qty } { unit } offen.| ).

    MODIFY ENTITIES OF zr_ewm_demand
      ENTITY Shortage
        EXECUTE AssignAlternative
        FROM VALUE #( ( DemandUUID             = demo-demand_uuid
                        SourceTaskNo           = 1
                        %param-AlternativeBinID = demo-alt_bin ) )
        RESULT DATA(assignment_result)
      FAILED DATA(assignment_failed)
      REPORTED DATA(assignment_reported).

    IF save_action( step            = `AssignAlternative`
                    result_count    = lines( assignment_result )
                    action_failed   = assignment_failed
                    action_reported = assignment_reported
                    out             = out ) = abap_false.
      RETURN.
    ENDIF.

    state = read_snapshot( demo ).
    IF state-demand_status <> 'PICKING' OR state-task_count <> 2 OR state-shortage_count <> 1
       OR state-shortage-status <> 'ASSIGNED' OR state-shortage-followup_task_no <> 2
       OR state-followup_task-status <> 'OPEN' OR state-followup_task-source_bin_id <> demo-alt_bin
       OR state-followup_task-planned_qty <> remainder_qty OR state-followup_task-confirmed_qty <> 0
       OR state-alt_stock-on_hand_qty <> remainder_qty OR state-alt_stock-reserved_qty <> remainder_qty.
      out->write( 'FEHLER – Unerwarteter Zustand nach der Zuweisung.' ).
      out->write( state ).
      RETURN.
    ENDIF.
    out->write( |2 OK – Folgeaufgabe 2 angelegt und { remainder_qty } { unit } am Alternativplatz reserviert.| ).

    IF confirm_pick( demo          = demo
                     task_no       = state-shortage-followup_task_no
                     confirmed_qty = remainder_qty
                     out           = out ) = abap_false.
      RETURN.
    ENDIF.

    state = read_snapshot( demo ).
    IF state-demand_status <> 'COMPLETED' OR state-task_count <> 2 OR state-shortage_count <> 1
       OR state-first_task-status <> 'SHORT_PICK' OR state-first_task-confirmed_qty <> first_pick_qty
       OR state-followup_task-status <> 'CONFIRMED' OR state-followup_task-confirmed_qty <> remainder_qty
       OR state-shortage-status <> 'RESOLVED' OR state-shortage-followup_task_no <> 2
       OR state-source_stock-on_hand_qty <> remainder_qty OR state-source_stock-reserved_qty <> 0
       OR state-source_stock-allocation_blocked <> 'X' OR state-alt_stock-bin_id <> demo-alt_bin
       OR state-alt_stock-on_hand_qty <> 0 OR state-alt_stock-reserved_qty <> 0.
      out->write( 'FEHLER – Unerwarteter Endzustand nach der Folgeentnahme.' ).
      out->write( state ).
      RETURN.
    ENDIF.

    out->write( |3 OK – { remainder_qty } { unit } aus Folgeaufgabe 2 bestätigt. Beide Reservierungen sind aufgelöst.| ).
    out->write( |DEMO OK – { first_pick_qty } + { remainder_qty } = { start_qty } { unit }, Bedarf COMPLETED, Fehlmenge RESOLVED.| ).
  ENDMETHOD.

  METHOD create_fixture.
    DATA bin_exists TYPE abap_bool.
    demo-demand_uuid = cl_system_uuid=>create_uuid_x16_static( ).
    demo-warehouse = 'DEMO'.

    DO 5 TIMES.
      DATA(seed_id) = cl_system_uuid=>create_uuid_c32_static( ).
      DATA(bin_suffix) = |{ seed_id(8) }{ seed_id+24(8) }|.
      demo-product = |DEMO-{ seed_id }|.
      demo-source_bin = |A-{ bin_suffix }|.
      demo-alt_bin = |B-{ bin_suffix }|.

      CLEAR bin_exists.
      SELECT SINGLE FROM zewm_bin FIELDS @abap_true
        WHERE warehouse_id = @demo-warehouse
          AND ( bin_id = @demo-source_bin OR bin_id = @demo-alt_bin )
        INTO @bin_exists.
      IF bin_exists = abap_false.
        EXIT.
      ENDIF.
    ENDDO.

    IF bin_exists = abap_true.
      IF out IS BOUND.
        out->write( 'In ZEWM_BIN war nach fünf Versuchen mindestens einer der generierten Plätze bereits belegt.' ).
      ENDIF.
      RAISE EXCEPTION TYPE cx_uuid_error.
    ENDIF.

    DATA seeded_at TYPE abp_locinst_lastchange_tstmpl.
    GET TIME STAMP FIELD seeded_at.

    DATA insert_table TYPE string.
    TRY.
        insert_table = 'ZEWM_BIN'.
        INSERT zewm_bin FROM TABLE @( VALUE #(
          ( warehouse_id = demo-warehouse bin_id = demo-source_bin
            description = |Demo-Quellplatz { demo-source_bin }| )
          ( warehouse_id = demo-warehouse bin_id = demo-alt_bin
            description = |Demo-Alternativplatz { demo-alt_bin }| ) ) ).

        insert_table = 'ZEWM_STOCK'.
        INSERT zewm_stock FROM TABLE @( VALUE #(
          ( warehouse_id = demo-warehouse bin_id = demo-source_bin product_id = demo-product
            base_uom = unit on_hand_qty = start_qty reserved_qty = start_qty
            local_last_changed_at = seeded_at )
          ( warehouse_id = demo-warehouse bin_id = demo-alt_bin product_id = demo-product
            base_uom = unit on_hand_qty = remainder_qty reserved_qty = 0
            local_last_changed_at = seeded_at ) ) ).

        insert_table = 'ZEWM_DEMAND'.
        INSERT zewm_demand FROM TABLE @( VALUE #(
          ( demand_uuid = demo-demand_uuid warehouse_id = demo-warehouse product_id = demo-product
            base_uom = unit requested_qty = start_qty status = 'PICKING'
            local_last_changed_at = seeded_at ) ) ).

        insert_table = 'ZEWM_TASK'.
        INSERT zewm_task FROM TABLE @( VALUE #(
          ( demand_uuid = demo-demand_uuid task_no = 1 source_bin_id = demo-source_bin
            base_uom = unit planned_qty = start_qty confirmed_qty = 0 status = 'OPEN'
            local_last_changed_at = seeded_at ) ) ).
      CATCH cx_sy_open_sql_db INTO DATA(db_error).
        ROLLBACK WORK.
        IF out IS BOUND.
          out->write( |Fehlgeschlagener INSERT in { insert_table }.| ).
          out->write( demo ).
          out->write( db_error->get_longtext( ) ).
        ENDIF.
        RAISE EXCEPTION db_error.
    ENDTRY.

    COMMIT WORK.
  ENDMETHOD.

  METHOD read_snapshot.
    SELECT SINGLE FROM zewm_demand FIELDS status
      WHERE demand_uuid = @demo-demand_uuid
      INTO @state-demand_status.

    SELECT FROM zewm_task FIELDS *
      WHERE demand_uuid = @demo-demand_uuid
      INTO TABLE @DATA(tasks).

    SELECT FROM zewm_shortage FIELDS *
      WHERE demand_uuid = @demo-demand_uuid
      INTO TABLE @DATA(shortages).

    SELECT FROM zewm_stock FIELDS *
      WHERE warehouse_id = @demo-warehouse AND product_id = @demo-product
      INTO TABLE @DATA(stocks).

    state-task_count = lines( tasks ).
    state-shortage_count = lines( shortages ).
    state-first_task = VALUE #( tasks[ task_no = 1 ] OPTIONAL ).
    state-followup_task = VALUE #( tasks[ task_no = 2 ] OPTIONAL ).
    state-shortage = VALUE #( shortages[ source_task_no = 1 ] OPTIONAL ).
    state-source_stock = VALUE #( stocks[ bin_id = demo-source_bin ] OPTIONAL ).
    state-alt_stock = VALUE #( stocks[ bin_id = demo-alt_bin ] OPTIONAL ).
  ENDMETHOD.

  METHOD confirm_pick.
    MODIFY ENTITIES OF zr_ewm_demand
      ENTITY Task
        EXECUTE ConfirmPick
        FROM VALUE #( ( DemandUUID          = demo-demand_uuid
                        TaskNo              = task_no
                        %param-ConfirmedQty = confirmed_qty
                        %param-ReasonCode   = reason ) )
        RESULT DATA(pick_result)
      FAILED DATA(pick_failed)
      REPORTED DATA(pick_reported).

    saved = save_action( step            = |ConfirmPick (Aufgabe { task_no })|
                         result_count    = lines( pick_result )
                         action_failed   = pick_failed
                         action_reported = pick_reported
                         out             = out ).
  ENDMETHOD.

  METHOD save_action.
    IF action_failed IS NOT INITIAL OR result_count <> 1.
      ROLLBACK ENTITIES.
      out->write( |FEHLER bei { step }. Die RAP-Transaktion wurde zurückgesetzt.| ).
      LOOP AT action_reported-task INTO DATA(task_message).
        IF task_message-%msg IS BOUND.
          out->write( task_message-%msg->if_message~get_text( ) ).
        ENDIF.
      ENDLOOP.
      LOOP AT action_reported-shortage INTO DATA(shortage_message).
        IF shortage_message-%msg IS BOUND.
          out->write( shortage_message-%msg->if_message~get_text( ) ).
        ENDIF.
      ENDLOOP.
      out->write( action_failed ).
      RETURN.
    ENDIF.

    COMMIT ENTITIES
      RESPONSE OF zr_ewm_demand
        FAILED DATA(demand_failed) REPORTED DATA(demand_reported)
      RESPONSE OF zr_ewm_stock
        FAILED DATA(stock_failed) REPORTED DATA(stock_reported).

    DATA(save_subrc) = sy-subrc.
    IF save_subrc <> 0 OR demand_failed IS NOT INITIAL OR stock_failed IS NOT INITIAL.
      ROLLBACK ENTITIES.
      out->write( |FEHLER beim RAP-Speichern von { step } (sy-subrc { save_subrc }).| ).
      out->write( demand_failed ).
      out->write( demand_reported ).
      out->write( stock_failed ).
      out->write( stock_reported ).
      RETURN.
    ENDIF.

    saved = abap_true.
  ENDMETHOD.
ENDCLASS.

