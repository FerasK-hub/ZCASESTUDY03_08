CLASS lcx_ewm_action DEFINITION INHERITING FROM cx_static_check FINAL.
  PUBLIC SECTION.
    DATA detail TYPE string READ-ONLY.
    METHODS constructor IMPORTING detail TYPE string.
ENDCLASS.

CLASS lcx_ewm_action IMPLEMENTATION.
  METHOD constructor.
    super->constructor( ).
    me->detail = detail.
  ENDMETHOD.
ENDCLASS.

CLASS lhc_ewm_demand DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    TYPES demand_row TYPE STRUCTURE FOR READ RESULT zr_ewm_demand.
    TYPES task_row TYPE STRUCTURE FOR READ RESULT zr_ewm_task.
    TYPES task_rows TYPE TABLE FOR READ RESULT zr_ewm_task.
    TYPES shortage_row TYPE STRUCTURE FOR READ RESULT zr_ewm_shortage.
    TYPES shortage_rows TYPE TABLE FOR READ RESULT zr_ewm_shortage.
    TYPES stock_row TYPE STRUCTURE FOR READ RESULT zr_ewm_stock.

    TYPES: BEGIN OF demand_state,
             demand     TYPE demand_row,
             tasks      TYPE task_rows,
             shortages  TYPE shortage_rows,
             picked_qty TYPE decfloat34,
             open_tasks TYPE i,
           END OF demand_state.

    METHODS confirm_pick FOR MODIFY
      IMPORTING keys FOR ACTION Task~ConfirmPick RESULT result.

    METHODS assign_alternative FOR MODIFY
      IMPORTING keys FOR ACTION Shortage~AssignAlternative RESULT result.

    METHODS read_demand_state
      IMPORTING demand_uuid  TYPE sysuuid_x16
      RETURNING VALUE(state) TYPE demand_state
      RAISING   lcx_ewm_action.

    METHODS lock_and_read_stock
      IMPORTING demand       TYPE demand_row
                bin_id       TYPE zewm_stock-bin_id
      RETURNING VALUE(stock) TYPE stock_row
      RAISING   lcx_ewm_action.

    METHODS update_stock
      IMPORTING stock TYPE stock_row
      RAISING   lcx_ewm_action.
ENDCLASS.

CLASS lhc_ewm_demand IMPLEMENTATION.
  METHOD read_demand_state.
    READ ENTITIES OF zr_ewm_demand IN LOCAL MODE
      ENTITY Demand
        ALL FIELDS WITH VALUE #( ( DemandUUID = demand_uuid ) )
        RESULT DATA(demands)
      ENTITY Demand BY \_Tasks
        ALL FIELDS WITH VALUE #( ( DemandUUID = demand_uuid ) )
        RESULT state-tasks
      ENTITY Demand BY \_Shortages
        ALL FIELDS WITH VALUE #( ( DemandUUID = demand_uuid ) )
        RESULT state-shortages
      FAILED DATA(read_failed).

    IF read_failed IS NOT INITIAL OR demands IS INITIAL.
      RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Der Kommissionierbedarf konnte nicht gelesen werden.' ).
    ENDIF.
    state-demand = demands[ 1 ].

    LOOP AT state-tasks INTO DATA(task).
      CASE task-Status.
        WHEN 'OPEN'.
          state-open_tasks = state-open_tasks + 1.
        WHEN 'CONFIRMED' OR 'SHORT_PICK'.
          state-picked_qty = state-picked_qty + task-ConfirmedQty.
      ENDCASE.
    ENDLOOP.
  ENDMETHOD.

  METHOD lock_and_read_stock.
    " Die gebundene Aktion hält bereits die Sperre des Bedarfs.
    SET LOCKS OF zr_ewm_stock
      ENTITY Stock
      FROM VALUE #( ( WarehouseID = demand-WarehouseID
                      BinID       = bin_id
                      ProductID   = demand-ProductID ) )
      FAILED DATA(lock_failed).

    IF lock_failed IS NOT INITIAL.
      RAISE EXCEPTION NEW lcx_ewm_action( detail = |Bestand am Platz { bin_id } konnte nicht gesperrt werden. Bitte aktualisieren.| ).
    ENDIF.

    READ ENTITIES OF zr_ewm_stock
      ENTITY Stock
        FIELDS ( BaseUom OnHandQty ReservedQty AllocationBlocked )
        WITH VALUE #( ( WarehouseID = demand-WarehouseID
                        BinID       = bin_id
                        ProductID   = demand-ProductID ) )
      RESULT DATA(stock_rows)
      FAILED DATA(read_failed).

    IF read_failed IS NOT INITIAL OR stock_rows IS INITIAL.
      RAISE EXCEPTION NEW lcx_ewm_action( detail = |Für Artikel { demand-ProductID } ist am Platz { bin_id } kein Bestand erfasst.| ).
    ENDIF.
    stock = stock_rows[ 1 ].

    IF stock-BaseUom <> demand-BaseUom OR stock-ReservedQty < 0 OR stock-ReservedQty > stock-OnHandQty.
      RAISE EXCEPTION NEW lcx_ewm_action( detail = |Der Bestand am Platz { bin_id } ist inkonsistent.| ).
    ENDIF.
  ENDMETHOD.

  METHOD update_stock.
    MODIFY ENTITIES OF zr_ewm_stock
      ENTITY Stock
        UPDATE FIELDS ( OnHandQty ReservedQty AllocationBlocked )
        WITH VALUE #( ( %tky              = stock-%tky
                        OnHandQty         = stock-OnHandQty
                        ReservedQty       = stock-ReservedQty
                        AllocationBlocked = stock-AllocationBlocked ) )
      FAILED DATA(update_failed).

    IF update_failed IS NOT INITIAL.
      RAISE EXCEPTION NEW lcx_ewm_action( detail = |Der Bestand am Platz { stock-BinID } konnte nicht gebucht werden.| ).
    ENDIF.
  ENDMETHOD.

  METHOD confirm_pick.
    DATA new_shortages TYPE TABLE FOR CREATE zr_ewm_demand\_Shortages.
    DATA previous_shortages TYPE TABLE FOR UPDATE zr_ewm_shortage.
    DATA missing_qty TYPE zewm_shortage-shortage_qty.
    DATA posted_at TYPE abp_creation_tstmpl.

    LOOP AT keys INTO DATA(key).
      CLEAR: new_shortages, previous_shortages.

      TRY.
          DATA(state) = read_demand_state( key-DemandUUID ).
          DATA(task) = VALUE task_row( state-tasks[ TaskNo = key-TaskNo ] OPTIONAL ).
          IF task IS INITIAL.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Die Kommissionieraufgabe wurde nicht gefunden.' ).
          ENDIF.

          DATA(actual_qty) = key-%param-ConfirmedQty.
          DATA(reason) = key-%param-ReasonCode.
          DATA(existing_case) = VALUE shortage_row( state-shortages[ SourceTaskNo = task-TaskNo ] OPTIONAL ).

          IF task-Status = 'CONFIRMED' OR task-Status = 'SHORT_PICK'.
            IF task-ConfirmedQty <> actual_qty OR
               ( task-Status = 'SHORT_PICK' AND ( existing_case IS INITIAL OR existing_case-ReasonCode <> reason ) ).
              RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Die Aufgabe wurde bereits mit anderen Angaben bestätigt.' ).
            ENDIF.

            APPEND VALUE #( %tky = key-%tky %param = CORRESPONDING #( task ) ) TO result.
            CONTINUE.
          ENDIF.

          IF task-Status <> 'OPEN' OR state-demand-Status <> 'PICKING'
             OR state-open_tasks <> 1 OR existing_case IS NOT INITIAL
             OR task-TaskNo < 1 OR task-PlannedQty <= 0 OR task-ConfirmedQty <> 0
             OR task-BaseUom <> state-demand-BaseUom
             OR task-PlannedQty <> state-demand-RequestedQty - state-picked_qty.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Die Aufgabe passt nicht zum offenen Kommissionierbedarf.' ).
          ENDIF.

          IF actual_qty < 0 OR actual_qty > task-PlannedQty.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = |Die Entnahmemenge muss zwischen 0 und { task-PlannedQty } { task-BaseUom } liegen.| ).
          ENDIF.

          missing_qty = task-PlannedQty - actual_qty.
          IF missing_qty > 0 AND reason IS INITIAL.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Bitte gib einen Fehlmengengrund an.' ).
          ENDIF.

          IF task-TaskNo > 1.
            DATA(previous_task_no) = task-TaskNo - 1.
            DATA(previous_case) = VALUE shortage_row(
              state-shortages[ SourceTaskNo = previous_task_no ] OPTIONAL ).
            IF previous_case IS INITIAL OR previous_case-Status <> 'ASSIGNED'
               OR previous_case-FollowUpTaskNo <> task-TaskNo
               OR previous_case-ShortageQty <> task-PlannedQty.
              RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Die Folgeaufgabe passt nicht zum zugewiesenen Fehlmengenfall.' ).
            ENDIF.

            previous_shortages = VALUE #( (
              %tky   = previous_case-%tky
              Status = COND #( WHEN missing_qty = 0 THEN 'RESOLVED' ELSE 'CONTINUED' ) ) ).
          ENDIF.

          IF missing_qty > 0.
            new_shortages = VALUE #( (
              %tky = state-demand-%tky
              %target = VALUE #( ( SourceTaskNo = task-TaskNo
                                   BaseUom      = task-BaseUom
                                   ShortageQty  = missing_qty
                                   ReasonCode   = reason
                                   Status       = 'OPEN' ) ) ) ).
          ENDIF.

          DATA(stock) = lock_and_read_stock( demand = state-demand bin_id = task-SourceBinID ).
          IF stock-ReservedQty < task-PlannedQty.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Der Quellbestand deckt die Aufgabenreservierung nicht mehr.' ).
          ENDIF.

          stock-OnHandQty = stock-OnHandQty - actual_qty.
          stock-ReservedQty = stock-ReservedQty - task-PlannedQty.
          IF missing_qty > 0.
            stock-AllocationBlocked = 'X'.
          ENDIF.

          GET TIME STAMP FIELD posted_at.
          DATA(posted_by) = cl_abap_context_info=>get_user_technical_name( ).

          MODIFY ENTITIES OF zr_ewm_demand IN LOCAL MODE
            ENTITY Task
              UPDATE FIELDS ( ConfirmedQty Status ConfirmedBy ConfirmedAt )
              WITH VALUE #( ( %tky         = task-%tky
                              ConfirmedQty = actual_qty
                              Status       = COND #( WHEN missing_qty = 0 THEN 'CONFIRMED' ELSE 'SHORT_PICK' )
                              ConfirmedBy  = posted_by
                              ConfirmedAt  = posted_at ) )
            ENTITY Demand
              UPDATE FIELDS ( Status )
              WITH VALUE #( ( %tky   = state-demand-%tky
                              Status = COND #( WHEN missing_qty = 0 THEN 'COMPLETED' ELSE 'SHORTAGE_OPEN' ) ) )
              CREATE BY \_Shortages AUTO FILL CID
              FIELDS ( SourceTaskNo BaseUom ShortageQty ReasonCode Status ) WITH new_shortages
            ENTITY Shortage
              UPDATE FIELDS ( Status ) WITH previous_shortages
            FAILED DATA(booking_failed).

          IF booking_failed IS NOT INITIAL.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Entnahme und Fehlmengenstatus konnten nicht gebucht werden.' ).
          ENDIF.
          update_stock( stock ).

          READ ENTITIES OF zr_ewm_demand IN LOCAL MODE
            ENTITY Task ALL FIELDS WITH VALUE #( ( %tky = key-%tky ) )
            RESULT DATA(confirmed_tasks)
            FAILED DATA(result_failed).
          IF result_failed IS NOT INITIAL OR confirmed_tasks IS INITIAL.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Das Buchungsergebnis konnte nicht gelesen werden.' ).
          ENDIF.

          APPEND VALUE #( %tky = key-%tky %param = CORRESPONDING #( confirmed_tasks[ 1 ] ) ) TO result.

        CATCH lcx_ewm_action INTO DATA(error).
          APPEND VALUE #( %tky                = key-%tky
                          %action-ConfirmPick = if_abap_behv=>mk-on
                          %fail-cause         = if_abap_behv=>cause-unspecific ) TO failed-task.
          APPEND VALUE #( %tky                = key-%tky
                          %action-ConfirmPick = if_abap_behv=>mk-on
                          %msg                = new_message_with_text(
                            severity = if_abap_behv_message=>severity-error
                            text     = error->detail ) ) TO reported-task.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.

  METHOD assign_alternative.
    DATA available_qty TYPE zewm_stock-on_hand_qty.
    DATA assigned_at TYPE abp_creation_tstmpl.

    LOOP AT keys INTO DATA(key).
      TRY.
          DATA(state) = read_demand_state( key-DemandUUID ).
          DATA(shortage) = VALUE shortage_row( state-shortages[ SourceTaskNo = key-SourceTaskNo ] OPTIONAL ).
          IF shortage IS INITIAL.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Der Fehlmengenfall wurde nicht gefunden.' ).
          ENDIF.

          DATA(alternative_bin) = key-%param-AlternativeBinID.
          IF alternative_bin IS INITIAL.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Bitte wähle einen Alternativplatz.' ).
          ENDIF.

          IF shortage-Status = 'ASSIGNED' OR shortage-Status = 'RESOLVED' OR shortage-Status = 'CONTINUED'.
            DATA(follow_up) = VALUE task_row( state-tasks[ TaskNo = shortage-FollowUpTaskNo ] OPTIONAL ).
            IF follow_up IS INITIAL.
              RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Die zugewiesene Folgeaufgabe wurde nicht gefunden.' ).
            ENDIF.
            IF follow_up-SourceBinID <> alternative_bin.
              RAISE EXCEPTION NEW lcx_ewm_action( detail = |Der Fall ist bereits Aufgabe { follow_up-TaskNo } am Platz { follow_up-SourceBinID } zugewiesen.| ).
            ENDIF.

            APPEND VALUE #( %tky = key-%tky %param = CORRESPONDING #( shortage ) ) TO result.
            CONTINUE.
          ENDIF.

          IF shortage-Status <> 'OPEN' OR state-demand-Status <> 'SHORTAGE_OPEN'
             OR state-open_tasks <> 0 OR shortage-FollowUpTaskNo <> 0
             OR shortage-ShortageQty <= 0 OR shortage-BaseUom <> state-demand-BaseUom
             OR shortage-ShortageQty <> state-demand-RequestedQty - state-picked_qty.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Der Fall passt nicht zur offenen Restmenge des Bedarfs.' ).
          ENDIF.

          DATA(source_task) = VALUE task_row( state-tasks[ TaskNo = shortage-SourceTaskNo ] OPTIONAL ).
          IF source_task IS INITIAL OR source_task-Status <> 'SHORT_PICK'
             OR source_task-BaseUom <> shortage-BaseUom
             OR source_task-PlannedQty - source_task-ConfirmedQty <> shortage-ShortageQty.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Der Fehlmengenfall passt nicht zur Quellaufgabe.' ).
          ENDIF.
          IF alternative_bin = source_task-SourceBinID.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Bitte wähle einen anderen Platz als den Quellplatz.' ).
          ENDIF.

          IF source_task-TaskNo < 1 OR source_task-TaskNo = 2147483647.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Für die Quellaufgabe kann keine Folgeaufgabennummer gebildet werden.' ).
          ENDIF.
          DATA(follow_up_no) = source_task-TaskNo + 1.
          IF line_exists( state-tasks[ TaskNo = follow_up_no ] ).
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Zu dieser Quellaufgabe existiert bereits eine Folgeaufgabe.' ).
          ENDIF.

          DATA(stock) = lock_and_read_stock( demand = state-demand bin_id = alternative_bin ).
          available_qty = stock-OnHandQty - stock-ReservedQty.
          IF stock-AllocationBlocked = 'X' OR available_qty < shortage-ShortageQty.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = |Am Platz { alternative_bin } sind nicht genügend { shortage-BaseUom } für die Restmenge verfügbar.| ).
          ENDIF.
          stock-ReservedQty = stock-ReservedQty + shortage-ShortageQty.

          GET TIME STAMP FIELD assigned_at.
          DATA(assigned_by) = cl_abap_context_info=>get_user_technical_name( ).

          MODIFY ENTITIES OF zr_ewm_demand IN LOCAL MODE
            ENTITY Demand
              CREATE BY \_Tasks AUTO FILL CID
              FIELDS ( TaskNo SourceBinID BaseUom PlannedQty ConfirmedQty Status )
              WITH VALUE #( ( %tky = state-demand-%tky
                              %target = VALUE #( ( TaskNo       = follow_up_no
                                                  SourceBinID  = alternative_bin
                                                  BaseUom      = shortage-BaseUom
                                                  PlannedQty   = shortage-ShortageQty
                                                  ConfirmedQty = 0
                                                  Status       = 'OPEN' ) ) ) )
              UPDATE FIELDS ( Status )
              WITH VALUE #( ( %tky = state-demand-%tky Status = 'PICKING' ) )
            ENTITY Shortage
              UPDATE FIELDS ( Status FollowUpTaskNo AssignedBy AssignedAt )
              WITH VALUE #( ( %tky           = shortage-%tky
                              Status         = 'ASSIGNED'
                              FollowUpTaskNo = follow_up_no
                              AssignedBy     = assigned_by
                              AssignedAt     = assigned_at ) )
            FAILED DATA(assignment_failed).

          IF assignment_failed IS NOT INITIAL.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Die Folgeaufgabe konnte nicht angelegt und zugewiesen werden.' ).
          ENDIF.
          update_stock( stock ).

          READ ENTITIES OF zr_ewm_demand IN LOCAL MODE
            ENTITY Shortage ALL FIELDS WITH VALUE #( ( %tky = key-%tky ) )
            RESULT DATA(assigned_shortages)
            FAILED DATA(result_failed).
          IF result_failed IS NOT INITIAL OR assigned_shortages IS INITIAL.
            RAISE EXCEPTION NEW lcx_ewm_action( detail = 'Das Zuweisungsergebnis konnte nicht gelesen werden.' ).
          ENDIF.

          APPEND VALUE #( %tky = key-%tky %param = CORRESPONDING #( assigned_shortages[ 1 ] ) ) TO result.

        CATCH lcx_ewm_action INTO DATA(error).
          APPEND VALUE #( %tky                       = key-%tky
                          %action-AssignAlternative  = if_abap_behv=>mk-on
                          %fail-cause                = if_abap_behv=>cause-unspecific ) TO failed-shortage.
          APPEND VALUE #( %tky                       = key-%tky
                          %action-AssignAlternative  = if_abap_behv=>mk-on
                          %msg                       = new_message_with_text(
                            severity = if_abap_behv_message=>severity-error
                            text     = error->detail ) ) TO reported-shortage.
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

