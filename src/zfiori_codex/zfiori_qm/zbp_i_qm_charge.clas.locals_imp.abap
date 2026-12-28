CLASS lhc_charge DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    CONSTANTS:
      status_open    TYPE zqm_charge-status VALUE 'Offen',
      status_passed  TYPE zqm_charge-status VALUE 'Prüfung bestanden',
      status_blocked TYPE zqm_charge-status VALUE 'Gesperrt',
      status_rework  TYPE zqm_charge-status VALUE 'Nacharbeit erforderlich',
      status_release TYPE zqm_charge-status VALUE 'Freigegeben'.

    CONSTANTS:
      demo_mode      TYPE abap_bool VALUE abap_true,
      demo_charge_42 TYPE sysuuid_x16 VALUE '00000000000000000000000000000042',
      demo_charge_43 TYPE sysuuid_x16 VALUE '00000000000000000000000000000043',
      demo_charge_44 TYPE sysuuid_x16 VALUE '00000000000000000000000000000044',
      demo_charge_45 TYPE sysuuid_x16 VALUE '00000000000000000000000000000045'.

    TYPES:
      release_keys   TYPE TABLE FOR ACTION IMPORT zi_qm_charge~Release,
      release_result TYPE TABLE FOR ACTION RESULT zi_qm_charge~Release,
      charge_updates TYPE TABLE FOR UPDATE zi_qm_charge,
      charge_rows    TYPE TABLE FOR READ RESULT zi_qm_charge,
      failed_charge  TYPE RESPONSE FOR FAILED EARLY zi_qm_charge,
      reported_charge TYPE RESPONSE FOR REPORTED EARLY zi_qm_charge.

    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      IMPORTING REQUEST requested_authorizations FOR Charge RESULT result.
    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR Charge RESULT result.
    METHODS record_measurement FOR MODIFY
      IMPORTING keys FOR ACTION Charge~RecordMeasurement RESULT result.
    METHODS request_rework FOR MODIFY
      IMPORTING keys FOR ACTION Charge~RequestRework RESULT result.
    METHODS release_charge FOR MODIFY
      IMPORTING keys FOR ACTION Charge~Release RESULT result.

    METHODS has_decision_authorization
      RETURNING VALUE(allowed) TYPE abap_bool.
    METHODS can_decide_for_charge
      IMPORTING charge_id TYPE sysuuid_x16
                has_authorization TYPE abap_bool
      RETURNING VALUE(allowed) TYPE abap_bool.
    METHODS decide
      IMPORTING keys TYPE release_keys
                new_status TYPE zqm_charge-status
      EXPORTING decision_result TYPE release_result
      CHANGING  failure TYPE failed_charge
                messages TYPE reported_charge.
    METHODS save_changes
      IMPORTING changes TYPE charge_updates
      EXPORTING rows TYPE charge_rows
      CHANGING  failure TYPE failed_charge
                messages TYPE reported_charge.
ENDCLASS.

CLASS lhc_charge IMPLEMENTATION.
  METHOD get_global_authorizations.
    IF requested_authorizations-%action-RecordMeasurement = if_abap_behv=>mk-on.
      result-%action-RecordMeasurement = if_abap_behv=>auth-allowed.
    ENDIF.

    DATA(permission) = COND #(
      WHEN demo_mode = abap_true OR has_decision_authorization( ) = abap_true
      THEN if_abap_behv=>auth-allowed
      ELSE if_abap_behv=>auth-unauthorized ).

    IF requested_authorizations-%action-RequestRework = if_abap_behv=>mk-on.
      result-%action-RequestRework = permission.
    ENDIF.
    IF requested_authorizations-%action-Release = if_abap_behv=>mk-on.
      result-%action-Release = permission.
    ENDIF.
  ENDMETHOD.

  METHOD has_decision_authorization.
    AUTHORITY-CHECK OBJECT 'ZQM_DEC' ID 'ACTVT' FIELD '16'.
    allowed = xsdbool( sy-subrc = 0 ).
  ENDMETHOD.

  METHOD can_decide_for_charge.
    allowed = xsdbool(
      has_authorization = abap_true OR
      ( demo_mode = abap_true AND
        ( charge_id = demo_charge_42 OR charge_id = demo_charge_43 OR
          charge_id = demo_charge_44 OR charge_id = demo_charge_45 ) ) ).
  ENDMETHOD.

  METHOD get_instance_features.
    READ ENTITIES OF zi_qm_charge IN LOCAL MODE
      ENTITY Charge FIELDS ( Status ) WITH CORRESPONDING #( keys )
      RESULT DATA(charges)
      FAILED failed.

    DATA(has_authorization) = has_decision_authorization( ).

    result = VALUE #(
      FOR charge IN charges
      LET decision_allowed = xsdbool(
        charge-Status = status_blocked AND can_decide_for_charge(
          charge_id = charge-ChargeId has_authorization = has_authorization ) = abap_true ) IN
      ( %tky = charge-%tky
        %action-RecordMeasurement = COND #(
          WHEN charge-Status = status_open THEN if_abap_behv=>fc-o-enabled
          ELSE if_abap_behv=>fc-o-disabled )
        %action-RequestRework = COND #(
          WHEN decision_allowed = abap_true THEN if_abap_behv=>fc-o-enabled
          ELSE if_abap_behv=>fc-o-disabled )
        %action-Release = COND #(
          WHEN decision_allowed = abap_true THEN if_abap_behv=>fc-o-enabled
          ELSE if_abap_behv=>fc-o-disabled ) ) ).
  ENDMETHOD.

  METHOD record_measurement.
    READ ENTITIES OF zi_qm_charge IN LOCAL MODE
      ENTITY Charge FIELDS ( Status LowerLimit UpperLimit MeasureUnit )
        WITH CORRESPONDING #( keys )
      RESULT DATA(charges)
      FAILED failed
      REPORTED reported.

    DATA changes TYPE charge_updates.
    DATA measured_value TYPE zqm_charge-measured_value.
    DATA(measured_by) = cl_abap_context_info=>get_user_technical_name( ).

    LOOP AT keys INTO DATA(key).
      READ TABLE charges INTO DATA(charge) WITH KEY %tky = key-%tky.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      DATA(value_text) = condense( CONV string( key-%param-MeasuredValue ) ).
      DATA(error_text) = COND string(
        WHEN charge-Status <> status_open
          THEN 'Für diese Charge liegt bereits eine Prüfung vor.'
        WHEN line_exists( changes[ %tky = key-%tky ] )
          THEN 'Pro Charge kann ein Messwert erfasst werden.'
        WHEN charge-MeasureUnit IS INITIAL OR charge-LowerLimit > charge-UpperLimit
          THEN 'Die Toleranz oder die Maßeinheit der Charge ist ungültig.'
        WHEN NOT matches( val = value_text pcre = '[+-]?[0-9]{1,10}([.,][0-9]{1,3})?' )
          THEN 'Messwert mit höchstens drei Nachkommastellen eingeben.' ).

      IF error_text IS NOT INITIAL.
        APPEND VALUE #( %tky = key-%tky %fail-cause = if_abap_behv=>cause-unspecific )
          TO failed-charge.
        APPEND VALUE #( %tky = key-%tky %msg = new_message_with_text(
          severity = if_abap_behv_message=>severity-error text = error_text ) )
          TO reported-charge.
        CONTINUE.
      ENDIF.

      REPLACE FIRST OCCURRENCE OF ',' IN value_text WITH '.'.
      measured_value = CONV #( value_text ).
      DATA(deviation) = COND zqm_charge-deviation(
        WHEN measured_value < charge-LowerLimit THEN 'Untergrenze'
        WHEN measured_value > charge-UpperLimit THEN 'Obergrenze' ).

      APPEND VALUE #(
        %tky = key-%tky
        MeasuredValue = measured_value
        MeasuredBy = measured_by
        MeasuredAt = utclong_current( )
        Deviation = deviation
        Status = COND #( WHEN deviation IS INITIAL THEN status_passed ELSE status_blocked )
        %control = VALUE #(
          MeasuredValue = if_abap_behv=>mk-on
          MeasuredBy = if_abap_behv=>mk-on
          MeasuredAt = if_abap_behv=>mk-on
          Deviation = if_abap_behv=>mk-on
          Status = if_abap_behv=>mk-on ) )
        TO changes.
    ENDLOOP.

    save_changes( EXPORTING changes = changes IMPORTING rows = DATA(saved_rows)
                  CHANGING failure = failed messages = reported ).
    result = VALUE #( FOR row IN saved_rows ( %tky = row-%tky %param = row ) ).
  ENDMETHOD.

  METHOD request_rework.
    decide( EXPORTING keys = CORRESPONDING #( keys ) new_status = status_rework
            IMPORTING decision_result = DATA(decisions)
            CHANGING failure = failed messages = reported ).
    result = CORRESPONDING #( decisions ).
  ENDMETHOD.

  METHOD release_charge.
    decide( EXPORTING keys = keys new_status = status_release
            IMPORTING decision_result = result
            CHANGING failure = failed messages = reported ).
  ENDMETHOD.

  METHOD decide.
    READ ENTITIES OF zi_qm_charge IN LOCAL MODE
      ENTITY Charge FIELDS ( Status ) WITH CORRESPONDING #( keys )
      RESULT DATA(charges)
      FAILED failure
      REPORTED messages.

    DATA changes TYPE charge_updates.
    DATA(decided_by) = cl_abap_context_info=>get_user_technical_name( ).
    DATA(has_authorization) = has_decision_authorization( ).

    LOOP AT keys INTO DATA(key).
      READ TABLE charges INTO DATA(charge) WITH KEY %tky = key-%tky.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      DATA(decision_allowed) = can_decide_for_charge(
        charge_id = charge-ChargeId has_authorization = has_authorization ).
      DATA(reason) = condense( CONV string( key-%param-Reason ) ).
      DATA(error_text) = COND string(
        WHEN decision_allowed = abap_false
          THEN 'Für diese Charge ist eine Freigabeberechtigung erforderlich.'
        WHEN charge-Status <> status_blocked
          THEN 'Eine Entscheidung ist nur für eine gesperrte Charge möglich.'
        WHEN line_exists( changes[ %tky = key-%tky ] )
          THEN 'Pro Charge ist eine Entscheidung möglich.'
        WHEN reason IS INITIAL THEN 'Eine Begründung ist erforderlich.' ).

      IF error_text IS NOT INITIAL.
        APPEND VALUE #( %tky = key-%tky %fail-cause = COND #(
          WHEN decision_allowed = abap_false THEN if_abap_behv=>cause-unauthorized
          ELSE if_abap_behv=>cause-unspecific ) )
          TO failure-charge.
        APPEND VALUE #( %tky = key-%tky %msg = new_message_with_text(
          severity = if_abap_behv_message=>severity-error text = error_text ) )
          TO messages-charge.
        CONTINUE.
      ENDIF.

      APPEND VALUE #(
        %tky = key-%tky
        Status = new_status
        DecisionReason = key-%param-Reason
        DecidedBy = decided_by
        DecidedAt = utclong_current( )
        %control = VALUE #(
          Status = if_abap_behv=>mk-on
          DecisionReason = if_abap_behv=>mk-on
          DecidedBy = if_abap_behv=>mk-on
          DecidedAt = if_abap_behv=>mk-on ) )
        TO changes.
    ENDLOOP.

    save_changes( EXPORTING changes = changes IMPORTING rows = DATA(saved_rows)
                  CHANGING failure = failure messages = messages ).
    decision_result = VALUE #( FOR row IN saved_rows ( %tky = row-%tky %param = row ) ).
  ENDMETHOD.

  METHOD save_changes.
    IF changes IS INITIAL.
      RETURN.
    ENDIF.

    MODIFY ENTITIES OF zi_qm_charge IN LOCAL MODE
      ENTITY Charge UPDATE FROM changes
      FAILED DATA(update_failed)
      REPORTED DATA(update_reported).

    APPEND LINES OF update_failed-charge TO failure-charge.
    APPEND LINES OF update_reported-charge TO messages-charge.

    DATA read_keys TYPE TABLE FOR READ IMPORT zi_qm_charge.
    LOOP AT changes INTO DATA(change).
      IF NOT line_exists( update_failed-charge[ %tky = change-%tky ] ).
        APPEND VALUE #( %tky = change-%tky ) TO read_keys.
      ENDIF.
    ENDLOOP.

    READ ENTITIES OF zi_qm_charge IN LOCAL MODE
      ENTITY Charge ALL FIELDS WITH read_keys
      RESULT rows.
  ENDMETHOD.
ENDCLASS.

