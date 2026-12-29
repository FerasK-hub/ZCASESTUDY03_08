CLASS lhc_ClarificationCase DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    TYPES ty_reading TYPE zisu_clcase-removal_reading.
    TYPES tt_updates TYPE TABLE FOR UPDATE ZI_ISUClarificationCase.
    TYPES tt_cases TYPE TABLE FOR READ RESULT ZI_ISUClarificationCase.
    TYPES ts_failed TYPE RESPONSE FOR FAILED EARLY ZI_ISUClarificationCase.
    TYPES ts_reported TYPE RESPONSE FOR REPORTED EARLY ZI_ISUClarificationCase.

    CONSTANTS status_open TYPE zisu_clcase-case_status VALUE 'O'.
    CONSTANTS status_checked TYPE zisu_clcase-case_status VALUE 'P'.
    CONSTANTS status_closed TYPE zisu_clcase-case_status VALUE 'C'.
    CONSTANTS missing_reading TYPE string VALUE `Ausbauzählerstand fehlt`.
    CONSTANTS closed_case TYPE string VALUE `Der Klärfall ist bereits abgeschlossen.`.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR ClarificationCase RESULT result.

    METHODS Erfassen FOR MODIFY
      IMPORTING keys FOR ACTION ClarificationCase~Erfassen RESULT result.

    METHODS Pruefen FOR MODIFY
      IMPORTING keys FOR ACTION ClarificationCase~Pruefen RESULT result.

    METHODS Abschliessen FOR MODIFY
      IMPORTING keys FOR ACTION ClarificationCase~Abschliessen RESULT result.

    METHODS get_reading_issue
      IMPORTING recorded TYPE zisu_clcase-reading_recorded
                reading  TYPE ty_reading
      RETURNING VALUE(issue) TYPE string.

    METHODS apply_changes
      IMPORTING updates TYPE tt_updates
      EXPORTING cases TYPE tt_cases
      CHANGING failed TYPE ts_failed
               reported TYPE ts_reported.
ENDCLASS.

CLASS lhc_ClarificationCase IMPLEMENTATION.
  METHOD get_instance_features.
    READ ENTITIES OF ZI_ISUClarificationCase IN LOCAL MODE
      ENTITY ClarificationCase
        FIELDS ( CaseStatus ) WITH CORRESPONDING #( keys )
        RESULT DATA(cases)
      FAILED failed.

    result = VALUE #(
      FOR case_data IN cases
      LET change_feature = COND #(
        WHEN case_data-CaseStatus = status_open OR case_data-CaseStatus = status_checked
        THEN if_abap_behv=>fc-o-enabled
        ELSE if_abap_behv=>fc-o-disabled ) IN
      ( %tky = case_data-%tky
        %features-%action-Erfassen = change_feature
        %features-%action-Pruefen = change_feature
        %features-%action-Abschliessen = COND #(
          WHEN case_data-CaseStatus = status_checked
          THEN if_abap_behv=>fc-o-enabled
          ELSE if_abap_behv=>fc-o-disabled ) ) ).
  ENDMETHOD.

  METHOD Erfassen.
    DATA updates TYPE tt_updates.

    READ ENTITIES OF ZI_ISUClarificationCase IN LOCAL MODE
      ENTITY ClarificationCase
        FIELDS ( CaseStatus RemovalReading ReadingRecorded ) WITH CORRESPONDING #( keys )
        RESULT DATA(current_cases)
      FAILED failed
      REPORTED reported.

    LOOP AT keys INTO DATA(action_key).
      READ TABLE current_cases INTO DATA(case_data) WITH KEY %tky = action_key-%tky.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      DATA(reading_text) = shift_left( val = CONV string( action_key-%param-ReadingText ) ).
      DATA(message_text) = CONV string( '' ).

      IF case_data-CaseStatus = status_closed.
        message_text = closed_case.
      ELSEIF reading_text IS INITIAL.
        message_text = |Bitte geben Sie den Ausbauzählerstand ein.|.
      ELSEIF NOT matches( val = reading_text pcre = `[0-9]{1,12}([,.][0-9]{1,3})?` ).
        message_text = |Geben Sie einen Wert ab 0 mit bis zu 12 Vorkomma- und 3 Nachkommastellen ein.|.
      ENDIF.

      IF message_text IS NOT INITIAL.
        APPEND VALUE #( %tky = action_key-%tky
                        %fail-cause = if_abap_behv=>cause-unspecific )
          TO failed-ClarificationCase.
        APPEND VALUE #( %tky = action_key-%tky
                        %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-error
                          text = message_text ) )
          TO reported-ClarificationCase.
        CONTINUE.
      ENDIF.

      REPLACE FIRST OCCURRENCE OF ',' IN reading_text WITH '.'.
      APPEND VALUE #( %tky = action_key-%tky
                      RemovalReading = CONV ty_reading( reading_text )
                      ReadingRecorded = abap_true
                      CaseStatus = status_open
                      %control-RemovalReading = if_abap_behv=>mk-on
                      %control-ReadingRecorded = if_abap_behv=>mk-on
                      %control-CaseStatus = if_abap_behv=>mk-on ) TO updates.
    ENDLOOP.

    apply_changes( EXPORTING updates = updates
                   IMPORTING cases = DATA(updated_cases)
                   CHANGING failed = failed reported = reported ).

    LOOP AT updated_cases INTO DATA(updated_case).
      DATA(previous_case) = current_cases[ %tky = updated_case-%tky ].

      IF previous_case-ReadingRecorded <> abap_true
         OR previous_case-RemovalReading <> updated_case-RemovalReading.
        MODIFY ENTITIES OF ZI_ISUClarificationCase IN LOCAL MODE
          ENTITY ClarificationCase
            CREATE BY \_ReadingHistory
              FIELDS ( OldReadingRecorded OldReading NewReading )
              WITH VALUE #( ( %tky = updated_case-%tky
                %target = VALUE #( ( %cid = 'ReadingChange'
                                    OldReadingRecorded = previous_case-ReadingRecorded
                                    OldReading = previous_case-RemovalReading
                                    NewReading = updated_case-RemovalReading ) ) ) )
          FAILED DATA(history_failed).

        IF history_failed IS NOT INITIAL.
          MODIFY ENTITIES OF ZI_ISUClarificationCase IN LOCAL MODE
            ENTITY ClarificationCase
              UPDATE FIELDS ( RemovalReading ReadingRecorded CaseStatus )
                WITH VALUE #( ( %tky = previous_case-%tky
                                RemovalReading = previous_case-RemovalReading
                                ReadingRecorded = previous_case-ReadingRecorded
                                CaseStatus = previous_case-CaseStatus ) )
            FAILED DATA(restore_failed).

          " The same locked instance was updated above. Abort the LUW if it cannot be restored.
          ASSERT restore_failed IS INITIAL.

          APPEND VALUE #( %tky = updated_case-%tky
                          %fail-cause = if_abap_behv=>cause-unspecific )
            TO failed-ClarificationCase.
          APPEND VALUE #( %tky = updated_case-%tky
                          %msg = new_message_with_text(
                            severity = if_abap_behv_message=>severity-error
                            text = |Die Änderung konnte nicht protokolliert werden.| ) )
            TO reported-ClarificationCase.
          CONTINUE.
        ENDIF.
      ENDIF.

      APPEND VALUE #( %tky = updated_case-%tky %param = updated_case ) TO result.
    ENDLOOP.

    LOOP AT failed-ClarificationCase ASSIGNING FIELD-SYMBOL(<failure>).
      CLEAR <failure>-%op.
      <failure>-%action-Erfassen = if_abap_behv=>mk-on.
    ENDLOOP.
    LOOP AT reported-ClarificationCase ASSIGNING FIELD-SYMBOL(<message>).
      CLEAR <message>-%op.
      <message>-%op-%action-Erfassen = if_abap_behv=>mk-on.
    ENDLOOP.

  ENDMETHOD.

  METHOD Pruefen.
    DATA updates TYPE tt_updates.

    READ ENTITIES OF ZI_ISUClarificationCase IN LOCAL MODE
      ENTITY ClarificationCase
        FIELDS ( CaseStatus RemovalReading ReadingRecorded ) WITH CORRESPONDING #( keys )
        RESULT DATA(current_cases)
      FAILED failed
      REPORTED reported.

    LOOP AT current_cases INTO DATA(case_data).
      IF case_data-CaseStatus = status_closed.
        APPEND VALUE #( %tky = case_data-%tky
                        %fail-cause = if_abap_behv=>cause-unspecific )
          TO failed-ClarificationCase.
        APPEND VALUE #( %tky = case_data-%tky
                        %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-error
                          text = closed_case ) )
          TO reported-ClarificationCase.
        CONTINUE.
      ENDIF.

      DATA(issue) = get_reading_issue( recorded = case_data-ReadingRecorded
                                      reading = case_data-RemovalReading ).
      DATA(new_status) = status_checked.
      IF issue IS NOT INITIAL.
        new_status = status_open.
        APPEND VALUE #( %tky = case_data-%tky
                        %element-RemovalReading = if_abap_behv=>mk-on
                        %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-warning
                          text = issue ) )
          TO reported-ClarificationCase.
      ENDIF.

      APPEND VALUE #( %tky = case_data-%tky
                      CaseStatus = new_status
                      %control-CaseStatus = if_abap_behv=>mk-on ) TO updates.
    ENDLOOP.

    apply_changes( EXPORTING updates = updates
                   IMPORTING cases = DATA(updated_cases)
                   CHANGING failed = failed reported = reported ).

    LOOP AT failed-ClarificationCase ASSIGNING FIELD-SYMBOL(<failure>).
      CLEAR <failure>-%op.
      <failure>-%action-Pruefen = if_abap_behv=>mk-on.
    ENDLOOP.
    LOOP AT reported-ClarificationCase ASSIGNING FIELD-SYMBOL(<message>).
      CLEAR <message>-%op.
      <message>-%op-%action-Pruefen = if_abap_behv=>mk-on.
    ENDLOOP.

    result = VALUE #( FOR updated_case IN updated_cases
                      ( %tky = updated_case-%tky %param = updated_case ) ).
  ENDMETHOD.

  METHOD Abschliessen.
    DATA updates TYPE tt_updates.

    READ ENTITIES OF ZI_ISUClarificationCase IN LOCAL MODE
      ENTITY ClarificationCase
        FIELDS ( CaseStatus RemovalReading ReadingRecorded ) WITH CORRESPONDING #( keys )
        RESULT DATA(current_cases)
      FAILED failed
      REPORTED reported.

    LOOP AT current_cases INTO DATA(case_data).
      DATA(message_text) = get_reading_issue( recorded = case_data-ReadingRecorded
                                             reading = case_data-RemovalReading ).
      IF case_data-CaseStatus = status_closed.
        message_text = closed_case.
      ELSEIF message_text IS INITIAL AND case_data-CaseStatus <> status_checked.
        message_text = |Prüfen Sie den Klärfall vor dem Abschluss.|.
      ENDIF.

      IF message_text IS NOT INITIAL.
        APPEND VALUE #( %tky = case_data-%tky
                        %fail-cause = if_abap_behv=>cause-unspecific )
          TO failed-ClarificationCase.
        APPEND VALUE #( %tky = case_data-%tky
                        %msg = new_message_with_text(
                          severity = if_abap_behv_message=>severity-error
                          text = message_text ) )
          TO reported-ClarificationCase.
        CONTINUE.
      ENDIF.

      APPEND VALUE #( %tky = case_data-%tky
                      CaseStatus = status_closed
                      %control-CaseStatus = if_abap_behv=>mk-on ) TO updates.
    ENDLOOP.

    apply_changes( EXPORTING updates = updates
                   IMPORTING cases = DATA(updated_cases)
                   CHANGING failed = failed reported = reported ).

    LOOP AT failed-ClarificationCase ASSIGNING FIELD-SYMBOL(<failure>).
      CLEAR <failure>-%op.
      <failure>-%action-Abschliessen = if_abap_behv=>mk-on.
    ENDLOOP.
    LOOP AT reported-ClarificationCase ASSIGNING FIELD-SYMBOL(<message>).
      CLEAR <message>-%op.
      <message>-%op-%action-Abschliessen = if_abap_behv=>mk-on.
    ENDLOOP.

    result = VALUE #( FOR updated_case IN updated_cases
                      ( %tky = updated_case-%tky %param = updated_case ) ).
  ENDMETHOD.

  METHOD get_reading_issue.
    IF recorded <> abap_true.
      issue = missing_reading.
    ELSEIF reading < 0.
      issue = |Der Ausbauzählerstand darf nicht negativ sein.|.
    ENDIF.
  ENDMETHOD.

  METHOD apply_changes.
    DATA read_keys TYPE TABLE FOR READ IMPORT ZI_ISUClarificationCase.

    IF updates IS INITIAL.
      RETURN.
    ENDIF.

    MODIFY ENTITIES OF ZI_ISUClarificationCase IN LOCAL MODE
      ENTITY ClarificationCase UPDATE FROM updates
      FAILED DATA(update_failed)
      REPORTED DATA(update_reported).

    APPEND LINES OF update_failed-ClarificationCase TO failed-ClarificationCase.
    APPEND LINES OF update_reported-ClarificationCase TO reported-ClarificationCase.
    APPEND LINES OF update_reported-%other TO reported-%other.

    LOOP AT updates INTO DATA(changed_case).
      IF NOT line_exists( update_failed-ClarificationCase[ %tky = changed_case-%tky ] ).
        APPEND VALUE #( %tky = changed_case-%tky ) TO read_keys.
      ENDIF.
    ENDLOOP.

    IF read_keys IS INITIAL.
      RETURN.
    ENDIF.

    READ ENTITIES OF ZI_ISUClarificationCase IN LOCAL MODE
      ENTITY ClarificationCase ALL FIELDS WITH read_keys
        RESULT cases
      FAILED DATA(read_failed)
      REPORTED DATA(read_reported).

    APPEND LINES OF read_failed-ClarificationCase TO failed-ClarificationCase.
    APPEND LINES OF read_reported-ClarificationCase TO reported-ClarificationCase.
    APPEND LINES OF read_reported-%other TO reported-%other.

    LOOP AT cases ASSIGNING FIELD-SYMBOL(<case>).
      <case>-CaseStatusText = SWITCH #( <case>-CaseStatus
                                       WHEN status_open THEN 'Offen'
                                       WHEN status_checked THEN 'Geprüft'
                                       WHEN status_closed THEN 'Abgeschlossen'
                                       ELSE 'Unbekannt' ).
      <case>-ClarificationReason = COND #( WHEN <case>-ReadingRecorded <> abap_true
                                         THEN missing_reading ).
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

