CLASS lcl_ppm_rules DEFINITION FINAL.
  PUBLIC SECTION.
    CLASS-METHODS check_outage
      IMPORTING plan              TYPE zi_ppm_plan
                outage            TYPE za_ppm_outageinput
      RETURNING VALUE(error_text) TYPE string.

    CLASS-METHODS check_schedule
      IMPORTING work_order        TYPE zi_ppm_order
                target_machine_id TYPE zppm_machine-machine_id
                new_start_at      TYPE utclong
      RETURNING VALUE(preview)    TYPE za_ppm_reschedulepreview.

  PRIVATE SECTION.
    TYPES: BEGIN OF ty_window,
             start_at TYPE utclong,
             end_at   TYPE utclong,
           END OF ty_window.

    CLASS-METHODS read_active_machine
      IMPORTING machine_id     TYPE zppm_machine-machine_id
      RETURNING VALUE(machine) TYPE zppm_machine.

    CLASS-METHODS make_utc_window
      IMPORTING plan_date      TYPE d
                plan_time_zone TYPE zppm_plan-time_zone
                start_time     TYPE t
                end_time       TYPE t
                next_day       TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(window)  TYPE ty_window.
ENDCLASS.

CLASS lcl_ppm_rules IMPLEMENTATION.
  METHOD read_active_machine.
    IF machine_id IS INITIAL.
      RETURN.
    ENDIF.

    SELECT SINGLE FROM zppm_machine
      FIELDS *
      WHERE machine_id = @machine_id
        AND is_active  = @abap_true
      INTO @machine.
  ENDMETHOD.

  METHOD make_utc_window.
    IF plan_date IS INITIAL OR plan_time_zone IS INITIAL.
      RETURN.
    ENDIF.

    DATA(end_date) = plan_date.
    IF next_day = abap_true.
      end_date = plan_date + 1.
    ENDIF.

    TRY.
        CONVERT DATE plan_date TIME start_time TIME ZONE plan_time_zone
          INTO UTCLONG window-start_at.
        CONVERT DATE end_date TIME end_time TIME ZONE plan_time_zone
          INTO UTCLONG window-end_at.
      CATCH cx_sy_conversion_no_date_time.
        CLEAR window.
    ENDTRY.
  ENDMETHOD.

  METHOD check_outage.
    CONSTANTS midnight TYPE t VALUE '000000'.

    IF outage-Reason IS INITIAL.
      error_text = `Gib einen Grund für die Störung an.`.
      RETURN.
    ENDIF.

    IF outage-OutageStartAt IS INITIAL OR outage-OutageEndAt IS INITIAL
       OR outage-OutageStartAt >= outage-OutageEndAt.
      error_text = `Beginn und Ende sind erforderlich. Das Ende muss nach dem Beginn liegen.`.
      RETURN.
    ENDIF.

    DATA(machine) = read_active_machine( outage-MachineID ).
    IF machine-machine_id IS INITIAL.
      error_text = `Wähle eine vorhandene, aktive Maschine.`.
      RETURN.
    ENDIF.

    DATA(plan_day) = make_utc_window(
      plan_date      = plan-PlanDate
      plan_time_zone = plan-PlanTimeZone
      start_time     = midnight
      end_time       = midnight
      next_day       = abap_true ).

    IF plan_day-start_at IS INITIAL OR plan_day-end_at IS INITIAL.
      error_text = `Der Tagesplan hat kein gültiges Datum mit SAP-Zeitzone.`.
    ELSEIF outage-OutageStartAt < plan_day-start_at OR outage-OutageEndAt > plan_day-end_at.
      error_text = `Das Ausfallfenster muss innerhalb des lokalen Planungsdatums liegen.`.
    ENDIF.
  ENDMETHOD.

  METHOD check_schedule.
    IF new_start_at IS INITIAL.
      preview-ConflictText = `Gib einen Startzeitpunkt für die Umplanung an.`.
      RETURN.
    ENDIF.

    IF work_order-DurationMin <= 0.
      preview-ConflictText = `Die Auftragsdauer muss größer als null sein.`.
      RETURN.
    ENDIF.

    TRY.
        preview-NewEndAt = utclong_add( val = new_start_at minutes = work_order-DurationMin ).
        IF work_order-DueAt IS NOT INITIAL AND preview-NewEndAt > work_order-DueAt.
          preview-DelayMinutes = utclong_diff( high = preview-NewEndAt low = work_order-DueAt ) / 60.
        ENDIF.
      CATCH cx_sy_arithmetic_overflow cx_sy_conversion_overflow cx_sy_conversion_no_date_time.
        preview-ConflictText = `Das berechnete Ende oder die Verspätung liegt außerhalb des gültigen Wertebereichs.`.
        RETURN.
    ENDTRY.

    DATA(machine) = read_active_machine( target_machine_id ).
    IF machine-machine_id IS INITIAL.
      preview-ConflictText = `Wähle eine vorhandene, aktive Zielmaschine.`.
      RETURN.
    ENDIF.

    IF work_order-RequiredCapability IS INITIAL OR machine-capability_code <> work_order-RequiredCapability.
      preview-ConflictText = `Die Zielmaschine besitzt die benötigte Fähigkeit für diesen Auftrag nicht.`.
      RETURN.
    ENDIF.

    READ ENTITIES OF zi_ppm_plan IN LOCAL MODE
      ENTITY Plan FIELDS ( PlanTimeZone ShiftStart ShiftEnd )
        WITH VALUE #( ( PlanDate = work_order-PlanDate ) )
        RESULT DATA(plans)
      ENTITY Plan BY \_Orders FIELDS ( OrderNo PlannedMachineID PlannedStartAt PlannedEndAt )
        WITH VALUE #( ( PlanDate = work_order-PlanDate ) )
        RESULT DATA(other_orders)
      ENTITY Plan BY \_Outages FIELDS ( MachineID OutageStartAt OutageEndAt )
        WITH VALUE #( ( PlanDate = work_order-PlanDate ) )
        RESULT DATA(outages)
      FAILED DATA(read_failed).

    IF plans IS INITIAL OR read_failed-plan IS NOT INITIAL
       OR read_failed-order IS NOT INITIAL OR read_failed-outage IS NOT INITIAL.
      preview-ConflictText = `Der Tagesplan mit Belegungen und Störungen konnte nicht gelesen werden.`.
      RETURN.
    ENDIF.

    DATA(plan) = plans[ 1 ].
    DATA(shift) = make_utc_window(
      plan_date      = work_order-PlanDate
      plan_time_zone = plan-PlanTimeZone
      start_time     = plan-ShiftStart
      end_time       = plan-ShiftEnd ).

    IF shift-start_at IS INITIAL OR shift-end_at IS INITIAL OR shift-start_at >= shift-end_at.
      preview-ConflictText = `Der Tagesplan hat kein gültiges Schichtfenster.`.
      RETURN.
    ENDIF.

    IF new_start_at < shift-start_at OR preview-NewEndAt > shift-end_at.
      preview-ConflictText = `Die neue Belegung muss vollständig innerhalb der Schicht liegen.`.
      RETURN.
    ENDIF.

    DATA(new_end_at) = preview-NewEndAt.
    LOOP AT outages ASSIGNING FIELD-SYMBOL(<outage>)
      WHERE MachineID = target_machine_id
        AND OutageStartAt < new_end_at
        AND OutageEndAt > new_start_at.
      IF <outage>-OutageStartAt IS NOT INITIAL AND <outage>-OutageStartAt < <outage>-OutageEndAt.
        preview-ConflictText = |Die Maschine { target_machine_id } ist im gewählten Zeitraum als ausgefallen gemeldet.|.
        RETURN.
      ENDIF.
    ENDLOOP.

    DATA(order_uuid) = work_order-OrderUUID.
    LOOP AT other_orders ASSIGNING FIELD-SYMBOL(<other_order>)
      WHERE OrderUUID <> order_uuid
        AND PlannedMachineID = target_machine_id
        AND PlannedStartAt < new_end_at
        AND PlannedEndAt > new_start_at.
      IF <other_order>-PlannedStartAt IS NOT INITIAL AND <other_order>-PlannedStartAt < <other_order>-PlannedEndAt.
        preview-ConflictText = |Maschine { target_machine_id } ist in diesem Zeitraum durch Auftrag { <other_order>-OrderNo } belegt.|.
        RETURN.
      ENDIF.
    ENDLOOP.

    preview-CanApply = abap_true.
  ENDMETHOD.
ENDCLASS.

CLASS lhc_plan DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS report_outage FOR MODIFY
      IMPORTING keys FOR ACTION Plan~ReportOutage RESULT result.
ENDCLASS.

CLASS lhc_plan IMPLEMENTATION.
  METHOD report_outage.
    READ ENTITIES OF zi_ppm_plan IN LOCAL MODE
      ENTITY Plan ALL FIELDS WITH CORRESPONDING #( keys )
        RESULT DATA(plans).

    LOOP AT keys INTO DATA(request).
      READ TABLE plans INTO DATA(plan) WITH KEY PlanDate = request-PlanDate.
      IF sy-subrc <> 0.
        APPEND VALUE #( %tky = request-%tky
                        %fail-cause = if_abap_behv=>cause-not_found
                        %op-%action-ReportOutage = if_abap_behv=>mk-on ) TO failed-plan.
        CONTINUE.
      ENDIF.

      DATA(outage) = CORRESPONDING za_ppm_outageinput( request-%param ).
      DATA(error_text) = lcl_ppm_rules=>check_outage(
        plan   = CORRESPONDING #( plan )
        outage = outage ).

      IF error_text IS INITIAL.
        MODIFY ENTITIES OF zi_ppm_plan IN LOCAL MODE
          ENTITY Plan CREATE BY \_Outages AUTO FILL CID
            FIELDS ( MachineID OutageStartAt OutageEndAt Reason )
            WITH VALUE #(
              ( %tky = request-%tky
                %target = VALUE #(
                  ( MachineID     = outage-MachineID
                    OutageStartAt = outage-OutageStartAt
                    OutageEndAt   = outage-OutageEndAt
                    Reason        = outage-Reason ) ) ) )
          FAILED DATA(create_failed).

        IF create_failed-plan IS NOT INITIAL OR create_failed-outage IS NOT INITIAL.
          error_text = `Die Störungsmeldung konnte nicht angelegt werden.`.
        ENDIF.
      ENDIF.

      IF error_text IS NOT INITIAL.
        APPEND VALUE #( %tky = request-%tky
                        %fail-cause = if_abap_behv=>cause-unspecific
                        %op-%action-ReportOutage = if_abap_behv=>mk-on ) TO failed-plan.
        APPEND VALUE #( %tky = request-%tky
                        %op-%action-ReportOutage = if_abap_behv=>mk-on
                        %msg = new_message_with_text( severity = if_abap_behv_message=>severity-error
                                                      text     = error_text ) ) TO reported-plan.
        CONTINUE.
      ENDIF.

      APPEND VALUE #( %tky = request-%tky %param = CORRESPONDING #( plan ) ) TO result.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

CLASS lhc_order DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS preview_reschedule FOR READ
      IMPORTING keys FOR FUNCTION Order~PreviewReschedule RESULT result.

    METHODS reschedule FOR MODIFY
      IMPORTING keys FOR ACTION Order~Reschedule RESULT result.

    METHODS validate_schedule FOR VALIDATE ON SAVE
      IMPORTING keys FOR Order~ValidateSchedule.
ENDCLASS.

CLASS lhc_order IMPLEMENTATION.
  METHOD preview_reschedule.
    READ ENTITIES OF zi_ppm_plan IN LOCAL MODE
      ENTITY Order FIELDS ( RequiredCapability DurationMin DueAt )
        WITH CORRESPONDING #( keys )
        RESULT DATA(orders)
      FAILED failed.

    LOOP AT keys INTO DATA(request).
      READ TABLE orders INTO DATA(work_order)
        WITH KEY PlanDate = request-PlanDate OrderUUID = request-OrderUUID.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      DATA(preview) = lcl_ppm_rules=>check_schedule(
        work_order        = CORRESPONDING #( work_order )
        target_machine_id = request-%param-TargetMachineID
        new_start_at      = request-%param-NewStartAt ).

      APPEND VALUE #( %tky = request-%tky %param = CORRESPONDING #( preview ) ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD reschedule.
    READ ENTITIES OF zi_ppm_plan IN LOCAL MODE
      ENTITY Order FIELDS ( RequiredCapability DurationMin DueAt )
        WITH CORRESPONDING #( keys )
        RESULT DATA(orders).

    LOOP AT keys INTO DATA(request).
      READ TABLE orders INTO DATA(work_order)
        WITH KEY PlanDate = request-PlanDate OrderUUID = request-OrderUUID.
      IF sy-subrc <> 0.
        APPEND VALUE #( %tky = request-%tky
                        %fail-cause = if_abap_behv=>cause-not_found
                        %op-%action-Reschedule = if_abap_behv=>mk-on ) TO failed-order.
        CONTINUE.
      ENDIF.

      DATA(preview) = lcl_ppm_rules=>check_schedule(
        work_order        = CORRESPONDING #( work_order )
        target_machine_id = request-%param-TargetMachineID
        new_start_at      = request-%param-NewStartAt ).

      DATA(error_text) = CONV string( preview-ConflictText ).
      IF preview-CanApply = abap_true.
        MODIFY ENTITIES OF zi_ppm_plan IN LOCAL MODE
          ENTITY Order UPDATE FIELDS ( PlannedMachineID PlannedStartAt PlannedEndAt )
            WITH VALUE #(
              ( %tky             = request-%tky
                PlannedMachineID = request-%param-TargetMachineID
                PlannedStartAt   = request-%param-NewStartAt
                PlannedEndAt     = preview-NewEndAt ) )
          FAILED DATA(update_failed).

        IF update_failed-order IS NOT INITIAL.
          error_text = `Die neue Auftragsbelegung konnte nicht übernommen werden.`.
        ENDIF.
      ENDIF.

      IF error_text IS NOT INITIAL.
        APPEND VALUE #( %tky = request-%tky
                        %fail-cause = if_abap_behv=>cause-unspecific
                        %op-%action-Reschedule = if_abap_behv=>mk-on ) TO failed-order.
        APPEND VALUE #( %tky = request-%tky
                        %path-Plan-PlanDate = request-PlanDate
                        %op-%action-Reschedule = if_abap_behv=>mk-on
                        %msg = new_message_with_text( severity = if_abap_behv_message=>severity-error
                                                      text     = error_text ) ) TO reported-order.
        CONTINUE.
      ENDIF.

      READ ENTITIES OF zi_ppm_plan IN LOCAL MODE
        ENTITY Order ALL FIELDS WITH VALUE #( ( %tky = request-%tky ) )
          RESULT DATA(updated_orders).

      LOOP AT updated_orders INTO DATA(updated_order).
        APPEND VALUE #( %tky = updated_order-%tky
                        %param = CORRESPONDING #( updated_order ) ) TO result.
      ENDLOOP.

      IF work_order-DueAt IS NOT INITIAL AND preview-NewEndAt > work_order-DueAt.
        APPEND VALUE #(
          %tky = request-%tky
          %path-Plan-PlanDate = request-PlanDate
          %op-%action-Reschedule = if_abap_behv=>mk-on
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-warning
            text = |Das neue Planende liegt { preview-DelayMinutes NUMBER = USER } Minuten nach dem Zieltermin.| )
        ) TO reported-order.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD validate_schedule.
    READ ENTITIES OF zi_ppm_plan IN LOCAL MODE
      ENTITY Order FIELDS ( RequiredCapability DurationMin DueAt PlannedMachineID PlannedStartAt PlannedEndAt )
        WITH CORRESPONDING #( keys )
        RESULT DATA(orders).

    LOOP AT orders INTO DATA(work_order).
      DATA(preview) = lcl_ppm_rules=>check_schedule(
        work_order        = CORRESPONDING #( work_order )
        target_machine_id = work_order-PlannedMachineID
        new_start_at      = work_order-PlannedStartAt ).

      DATA(error_text) = CONV string( preview-ConflictText ).
      IF preview-CanApply = abap_true AND work_order-PlannedEndAt <> preview-NewEndAt.
        error_text = `Das Planende muss dem geplanten Beginn plus der Auftragsdauer entsprechen.`.
      ENDIF.

      IF error_text IS NOT INITIAL.
        APPEND VALUE #( %tky = work_order-%tky %fail-cause = if_abap_behv=>cause-unspecific ) TO failed-order.
        APPEND VALUE #( %tky = work_order-%tky
                        %path-Plan-PlanDate = work_order-PlanDate
                        %msg = new_message_with_text( severity = if_abap_behv_message=>severity-error
                                                      text     = error_text ) ) TO reported-order.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

CLASS lhc_outage DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS validate_outage FOR VALIDATE ON SAVE
      IMPORTING keys FOR Outage~ValidateOutage.
ENDCLASS.

CLASS lhc_outage IMPLEMENTATION.
  METHOD validate_outage.
    READ ENTITIES OF zi_ppm_plan IN LOCAL MODE
      ENTITY Outage FIELDS ( MachineID OutageStartAt OutageEndAt Reason )
        WITH CORRESPONDING #( keys )
        RESULT DATA(outages)
      ENTITY Outage BY \_Plan FIELDS ( PlanTimeZone )
        WITH CORRESPONDING #( keys )
        RESULT DATA(plans).

    LOOP AT outages INTO DATA(outage).
      READ TABLE plans INTO DATA(plan) WITH KEY PlanDate = outage-PlanDate.
      DATA(error_text) = COND string(
        WHEN sy-subrc = 0 THEN lcl_ppm_rules=>check_outage(
          plan   = CORRESPONDING #( plan )
          outage = CORRESPONDING #( outage ) )
        ELSE `Der zugehörige Tagesplan konnte nicht gelesen werden.` ).

      IF error_text IS NOT INITIAL.
        APPEND VALUE #( %tky = outage-%tky %fail-cause = if_abap_behv=>cause-unspecific ) TO failed-outage.
        APPEND VALUE #( %tky = outage-%tky
                        %path-Plan-PlanDate = outage-PlanDate
                        %msg = new_message_with_text( severity = if_abap_behv_message=>severity-error
                                                      text     = error_text ) ) TO reported-outage.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

