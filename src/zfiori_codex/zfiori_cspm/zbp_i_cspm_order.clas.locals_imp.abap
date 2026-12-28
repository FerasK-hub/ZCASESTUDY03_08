CLASS lhc_ServiceOrder DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    CONSTANTS:
      status_open        TYPE zcspm_order-status VALUE 'O',
      status_assigned    TYPE zcspm_order-status VALUE 'Z',
      status_in_progress TYPE zcspm_order-status VALUE 'B',
      status_completed   TYPE zcspm_order-status VALUE 'A',
      priority_normal    TYPE zcspm_order-priority VALUE '3'.

    CONSTANTS:
      action_priority TYPE string VALUE 'SetPriority',
      action_assign   TYPE string VALUE 'AssignTechnician',
      action_start    TYPE string VALUE 'StartWork',
      action_complete TYPE string VALUE 'CompleteOrder'.

    TYPES:
      ty_read_key     TYPE STRUCTURE FOR READ IMPORT zi_cspm_order,
      tt_read_keys    TYPE TABLE FOR READ IMPORT zi_cspm_order,
      tt_orders       TYPE TABLE FOR READ RESULT zi_cspm_order,
      ty_update       TYPE STRUCTURE FOR UPDATE zi_cspm_order,
      tt_updates      TYPE TABLE FOR UPDATE zi_cspm_order,
      ty_failed       TYPE RESPONSE FOR FAILED EARLY zi_cspm_order,
      ty_reported     TYPE RESPONSE FOR REPORTED EARLY zi_cspm_order,
      tt_technicians  TYPE HASHED TABLE OF zcspm_technician_id
                           WITH UNIQUE KEY table_line.

    TYPES:
      BEGIN OF ty_action_request,
        order_key     TYPE ty_read_key,
        priority      TYPE zcspm_order-priority,
        technician_id TYPE zcspm_technician_id,
        cause_text    TYPE zcspm_order-cause_text,
        measure_text  TYPE zcspm_order-measure_text,
      END OF ty_action_request,
      tt_action_requests TYPE STANDARD TABLE OF ty_action_request WITH EMPTY KEY.

    METHODS SetInitialValues FOR DETERMINE ON MODIFY
      IMPORTING keys FOR ServiceOrder~SetInitialValues.

    METHODS ValidateNewOrder FOR VALIDATE ON SAVE
      IMPORTING keys FOR ServiceOrder~ValidateNewOrder.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR ServiceOrder RESULT result.

    METHODS SetPriority FOR MODIFY
      IMPORTING keys FOR ACTION ServiceOrder~SetPriority RESULT result.

    METHODS AssignTechnician FOR MODIFY
      IMPORTING keys FOR ACTION ServiceOrder~AssignTechnician RESULT result.

    METHODS StartWork FOR MODIFY
      IMPORTING keys FOR ACTION ServiceOrder~StartWork RESULT result.

    METHODS CompleteOrder FOR MODIFY
      IMPORTING keys FOR ACTION ServiceOrder~CompleteOrder RESULT result.

    METHODS get_own_technicians
      RETURNING VALUE(technicians) TYPE tt_technicians.

    METHODS execute_order_action
      IMPORTING action_name    TYPE string
                requests       TYPE tt_action_requests
      EXPORTING changed_orders TYPE tt_orders
      CHANGING  failed         TYPE ty_failed
                reported       TYPE ty_reported.
ENDCLASS.


CLASS lhc_ServiceOrder IMPLEMENTATION.

  METHOD SetInitialValues.
    READ ENTITIES OF zi_cspm_order IN LOCAL MODE
      ENTITY ServiceOrder
        FIELDS ( Status Priority )
        WITH CORRESPONDING #( keys )
      RESULT DATA(orders).

    MODIFY ENTITIES OF zi_cspm_order IN LOCAL MODE
      ENTITY ServiceOrder
        UPDATE FIELDS ( Status Priority )
        WITH VALUE #(
          FOR order IN orders WHERE ( Status IS INITIAL OR Priority IS INITIAL )
          ( %tky     = order-%tky
            Status   = COND #( WHEN order-Status IS INITIAL
                               THEN status_open ELSE order-Status )
            Priority = COND #( WHEN order-Priority IS INITIAL
                               THEN priority_normal ELSE order-Priority ) ) )
      REPORTED DATA(update_reported).

    reported = CORRESPONDING #( DEEP update_reported ).
  ENDMETHOD.


  METHOD ValidateNewOrder.
    READ ENTITIES OF zi_cspm_order IN LOCAL MODE
      ENTITY ServiceOrder
        FIELDS ( AssetId FaultTypeId ShortText )
        WITH CORRESPONDING #( keys )
      RESULT DATA(orders).

    IF orders IS INITIAL.
      RETURN.
    ENDIF.

    DATA assets TYPE HASHED TABLE OF zcspm_asset_id WITH UNIQUE KEY table_line.
    DATA faults TYPE HASHED TABLE OF zcspm_fault_type_id WITH UNIQUE KEY table_line.

    SELECT FROM zi_cspm_asset
      FIELDS AssetId
      FOR ALL ENTRIES IN @orders
      WHERE AssetId = @orders-AssetId
      INTO TABLE @assets.

    SELECT FROM zi_cspm_fault
      FIELDS FaultTypeId
      FOR ALL ENTRIES IN @orders
      WHERE FaultTypeId = @orders-FaultTypeId
      INTO TABLE @faults.

    LOOP AT orders INTO DATA(order).
      DATA(asset_invalid) = xsdbool(
        order-AssetId IS INITIAL OR NOT line_exists( assets[ table_line = order-AssetId ] ) ).
      DATA(fault_invalid) = xsdbool(
        order-FaultTypeId IS INITIAL OR NOT line_exists( faults[ table_line = order-FaultTypeId ] ) ).
      DATA(short_text_missing) = xsdbool(
        NOT contains( val = order-ShortText pcre = '[^[:space:]]' ) ).

      IF asset_invalid = abap_false AND fault_invalid = abap_false
         AND short_text_missing = abap_false.
        CONTINUE.
      ENDIF.

      APPEND VALUE #( %tky = order-%tky
                      %fail-cause = if_abap_behv=>cause-unspecific )
        TO failed-ServiceOrder.

      IF asset_invalid = abap_true.
        APPEND VALUE #( %tky = order-%tky
                        %element-AssetId = if_abap_behv=>mk-on
                        %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-error
                          text     = 'Wähle eine vorhandene Anlage.' ) )
          TO reported-ServiceOrder.
      ENDIF.

      IF fault_invalid = abap_true.
        APPEND VALUE #( %tky = order-%tky
                        %element-FaultTypeId = if_abap_behv=>mk-on
                        %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-error
                          text     = 'Wähle eine gültige Störungsart.' ) )
          TO reported-ServiceOrder.
      ENDIF.

      IF short_text_missing = abap_true.
        APPEND VALUE #( %tky = order-%tky
                        %element-ShortText = if_abap_behv=>mk-on
                        %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-error
                          text     = 'Gib einen Kurztext zur Störung ein.' ) )
          TO reported-ServiceOrder.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD get_instance_features.
    READ ENTITIES OF zi_cspm_order IN LOCAL MODE
      ENTITY ServiceOrder
        FIELDS ( Status TechnicianId )
        WITH CORRESPONDING #( keys )
      RESULT DATA(orders)
      FAILED failed
      REPORTED reported.

    DATA(own_technicians) = get_own_technicians( ).

    result = VALUE #(
      FOR order IN orders
      LET can_dispatch = xsdbool( order-Status = status_open OR order-Status = status_assigned )
          is_owner     = xsdbool( line_exists( own_technicians[ table_line = order-TechnicianId ] ) )
      IN
      ( %tky = order-%tky
        %features-%action-SetPriority = COND #(
          WHEN can_dispatch = abap_true
          THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled )
        %features-%action-AssignTechnician = COND #(
          WHEN can_dispatch = abap_true
          THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled )
        %features-%action-StartWork = COND #(
          WHEN is_owner = abap_true AND order-Status = status_assigned
          THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled )
        %features-%action-CompleteOrder = COND #(
          WHEN is_owner = abap_true AND order-Status = status_in_progress
          THEN if_abap_behv=>fc-o-enabled ELSE if_abap_behv=>fc-o-disabled ) ) ).
  ENDMETHOD.


  METHOD SetPriority.
    execute_order_action(
      EXPORTING action_name = action_priority
                requests    = VALUE #(
                  FOR key IN keys
                  ( order_key = VALUE #( %tky = key-%tky )
                    priority  = key-%param-Priority ) )
      IMPORTING changed_orders = DATA(changed_orders)
      CHANGING  failed = failed reported = reported ).

    result = VALUE #( FOR order IN changed_orders
                      ( %tky = order-%tky %param = order ) ).
  ENDMETHOD.


  METHOD AssignTechnician.
    execute_order_action(
      EXPORTING action_name = action_assign
                requests    = VALUE #(
                  FOR key IN keys
                  ( order_key     = VALUE #( %tky = key-%tky )
                    technician_id = key-%param-TechnicianId ) )
      IMPORTING changed_orders = DATA(changed_orders)
      CHANGING  failed = failed reported = reported ).

    result = VALUE #( FOR order IN changed_orders
                      ( %tky = order-%tky %param = order ) ).
  ENDMETHOD.


  METHOD StartWork.
    execute_order_action(
      EXPORTING action_name = action_start
                requests    = VALUE #(
                  FOR key IN keys ( order_key = VALUE #( %tky = key-%tky ) ) )
      IMPORTING changed_orders = DATA(changed_orders)
      CHANGING  failed = failed reported = reported ).

    result = VALUE #( FOR order IN changed_orders
                      ( %tky = order-%tky %param = order ) ).
  ENDMETHOD.


  METHOD CompleteOrder.
    execute_order_action(
      EXPORTING action_name = action_complete
                requests    = VALUE #(
                  FOR key IN keys
                  ( order_key    = VALUE #( %tky = key-%tky )
                    cause_text   = key-%param-CauseText
                    measure_text = key-%param-MeasureText ) )
      IMPORTING changed_orders = DATA(changed_orders)
      CHANGING  failed = failed reported = reported ).

    result = VALUE #( FOR order IN changed_orders
                      ( %tky = order-%tky %param = order ) ).
  ENDMETHOD.


  METHOD get_own_technicians.
    DATA(user_name) = cl_abap_context_info=>get_user_technical_name( ).

    IF user_name IS INITIAL OR strlen( user_name ) > 12.
      RETURN.
    ENDIF.

    DATA sap_user TYPE zcspm_tech-sap_user.
    sap_user = user_name.

    SELECT FROM zi_cspm_tech
      FIELDS TechnicianId
      WHERE SapUser = @sap_user
      INTO TABLE @technicians.
  ENDMETHOD.


  METHOD execute_order_action.
    IF requests IS INITIAL.
      RETURN.
    ENDIF.

    READ ENTITIES OF zi_cspm_order IN LOCAL MODE
      ENTITY ServiceOrder
        FIELDS ( Status Priority TechnicianId )
        WITH VALUE #( FOR read_request IN requests ( %tky = read_request-order_key-%tky ) )
      RESULT DATA(orders)
      FAILED DATA(read_failed)
      REPORTED DATA(read_reported).

    APPEND LINES OF read_failed-ServiceOrder TO failed-ServiceOrder.
    APPEND LINES OF read_reported-ServiceOrder TO reported-ServiceOrder.
    APPEND LINES OF read_reported-%other TO reported-%other.

    DATA eligible_technicians TYPE tt_technicians.

    CASE action_name.
      WHEN action_assign.
        DATA technician_ids TYPE RANGE OF zcspm_technician_id.
        technician_ids = VALUE #(
          FOR assignment_request IN requests
          ( sign = 'I' option = 'EQ' low = assignment_request-technician_id ) ).

        SELECT FROM zi_cspm_tech
          FIELDS TechnicianId
          WHERE TechnicianId IN @technician_ids
            AND IsActive = @abap_true
          INTO TABLE @eligible_technicians.

      WHEN action_start OR action_complete.
        eligible_technicians = get_own_technicians( ).
    ENDCASE.

    DATA updates TYPE tt_updates.
    DATA successful_keys TYPE tt_read_keys.
    DATA action_time TYPE timestampl.
    GET TIME STAMP FIELD action_time.

    LOOP AT requests INTO DATA(request).
      READ TABLE orders WITH KEY OrderUUID = request-order_key-OrderUUID INTO DATA(order).
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      DATA(change) = VALUE ty_update( %tky = order-%tky ).
      DATA(error_text) = ``.
      DATA(fail_cause) = if_abap_behv=>cause-unspecific.
      DATA(can_dispatch) = xsdbool( order-Status = status_open OR order-Status = status_assigned ).
      DATA(is_owner) = xsdbool(
        line_exists( eligible_technicians[ table_line = order-TechnicianId ] ) ).

      CASE action_name.
        WHEN action_priority.
          IF can_dispatch = abap_false.
            error_text = 'Die Priorität kann nur bei offenen oder zugewiesenen Aufträgen geändert werden.'.
          ELSEIF request-priority CN '1234'.
            error_text = 'Wähle eine Priorität von 1 (Kritisch) bis 4 (Niedrig).'.
          ELSEIF order-Priority <> request-priority.
            change-Priority = request-priority.
            change-%control-Priority = if_abap_behv=>mk-on.
          ENDIF.

        WHEN action_assign.
          IF can_dispatch = abap_false.
            error_text = 'Eine Zuweisung ist nur vor Beginn der Bearbeitung möglich.'.
          ELSEIF request-technician_id IS INITIAL
              OR NOT line_exists( eligible_technicians[ table_line = request-technician_id ] ).
            error_text = 'Wähle einen aktiven Techniker.'.
          ELSEIF order-Status <> status_assigned OR order-TechnicianId <> request-technician_id.
            change-Status       = status_assigned.
            change-TechnicianId = request-technician_id.
            change-AssignedAt   = action_time.
            change-%control-Status       = if_abap_behv=>mk-on.
            change-%control-TechnicianId = if_abap_behv=>mk-on.
            change-%control-AssignedAt   = if_abap_behv=>mk-on.
          ENDIF.

        WHEN action_start.
          IF order-Status <> status_assigned.
            error_text = 'Nur zugewiesene Aufträge können gestartet werden.'.
          ELSEIF is_owner = abap_false.
            error_text = 'Nur der zugewiesene Techniker kann die Bearbeitung starten.'.
            fail_cause = if_abap_behv=>cause-unauthorized.
          ELSE.
            change-Status    = status_in_progress.
            change-StartedAt = action_time.
            change-%control-Status    = if_abap_behv=>mk-on.
            change-%control-StartedAt = if_abap_behv=>mk-on.
          ENDIF.

        WHEN action_complete.
          IF order-Status <> status_in_progress.
            error_text = 'Nur Aufträge in Bearbeitung können abgeschlossen werden.'.
          ELSEIF is_owner = abap_false.
            error_text = 'Nur der zugewiesene Techniker kann den Auftrag abschließen.'.
            fail_cause = if_abap_behv=>cause-unauthorized.
          ELSEIF NOT contains( val = request-cause_text pcre = '[^[:space:]]' )
              OR NOT contains( val = request-measure_text pcre = '[^[:space:]]' ).
            error_text = 'Gib Ursache und Reparaturmaßnahme ein.'.
          ELSE.
            change-Status      = status_completed.
            change-CauseText   = request-cause_text.
            change-MeasureText = request-measure_text.
            change-CompletedAt = action_time.
            change-%control-Status      = if_abap_behv=>mk-on.
            change-%control-CauseText   = if_abap_behv=>mk-on.
            change-%control-MeasureText = if_abap_behv=>mk-on.
            change-%control-CompletedAt = if_abap_behv=>mk-on.
          ENDIF.
      ENDCASE.

      IF error_text IS NOT INITIAL.
        APPEND VALUE #( %tky = order-%tky %fail-cause = fail_cause )
          TO failed-ServiceOrder.
        APPEND VALUE #( %tky = order-%tky
                        %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-error
                          text     = error_text ) )
          TO reported-ServiceOrder.
        CONTINUE.
      ENDIF.

      IF change-%control IS NOT INITIAL.
        APPEND change TO updates.
      ENDIF.
      APPEND VALUE #( %tky = order-%tky ) TO successful_keys.
    ENDLOOP.

    IF updates IS NOT INITIAL.
      MODIFY ENTITIES OF zi_cspm_order IN LOCAL MODE
        ENTITY ServiceOrder
          UPDATE FROM updates
        FAILED DATA(update_failed)
        REPORTED DATA(update_reported).

      APPEND LINES OF update_failed-ServiceOrder TO failed-ServiceOrder.
      APPEND LINES OF update_reported-ServiceOrder TO reported-ServiceOrder.
      APPEND LINES OF update_reported-%other TO reported-%other.

      LOOP AT update_failed-ServiceOrder INTO DATA(update_failure).
        DELETE successful_keys WHERE OrderUUID = update_failure-OrderUUID.
      ENDLOOP.
    ENDIF.

    IF successful_keys IS NOT INITIAL.
      READ ENTITIES OF zi_cspm_order IN LOCAL MODE
        ENTITY ServiceOrder
          ALL FIELDS WITH successful_keys
        RESULT changed_orders
        FAILED DATA(result_failed)
        REPORTED DATA(result_reported).

      APPEND LINES OF result_failed-ServiceOrder TO failed-ServiceOrder.
      APPEND LINES OF result_reported-ServiceOrder TO reported-ServiceOrder.
      APPEND LINES OF result_reported-%other TO reported-%other.
    ENDIF.

    DATA operation LIKE LINE OF failed-ServiceOrder.
    CASE action_name.
      WHEN action_priority.
        operation-%op-%action-SetPriority = if_abap_behv=>mk-on.
      WHEN action_assign.
        operation-%op-%action-AssignTechnician = if_abap_behv=>mk-on.
      WHEN action_start.
        operation-%op-%action-StartWork = if_abap_behv=>mk-on.
      WHEN action_complete.
        operation-%op-%action-CompleteOrder = if_abap_behv=>mk-on.
    ENDCASE.

    LOOP AT failed-ServiceOrder ASSIGNING FIELD-SYMBOL(<failure>).
      <failure>-%op = operation-%op.
    ENDLOOP.
    LOOP AT reported-ServiceOrder ASSIGNING FIELD-SYMBOL(<message>).
      <message>-%op = CORRESPONDING #( operation-%op ).
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

