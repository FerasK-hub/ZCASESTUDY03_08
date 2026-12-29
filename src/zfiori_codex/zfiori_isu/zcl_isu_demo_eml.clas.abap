CLASS zcl_isu_demo_eml DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    CONSTANTS demo_uuid TYPE sysuuid_x16 VALUE '00000000000000000000000000015001'.
    CONSTANTS demo_number TYPE zisu_clcase-case_number VALUE 'ISU-DEMO-001'.
    CONSTANTS test_number TYPE zisu_clcase-case_number VALUE 'ISU-TEST-001'.
    CONSTANTS missing_reading TYPE string VALUE `Ausbauzählerstand fehlt`.

    METHODS insert_case
      IMPORTING case_uuid TYPE sysuuid_x16
                case_number TYPE zisu_clcase-case_number
      RETURNING VALUE(created) TYPE abap_bool.

    METHODS run_scenario
      IMPORTING case_uuid TYPE sysuuid_x16
                out TYPE REF TO if_oo_adt_classrun_out
      RETURNING VALUE(passed) TYPE abap_bool.

    METHODS expect_close_rejected
      IMPORTING case_uuid TYPE sysuuid_x16
                recorded TYPE abap_bool
                step TYPE string
                out TYPE REF TO if_oo_adt_classrun_out
      RETURNING VALUE(passed) TYPE abap_bool.

    METHODS commit_and_verify
      IMPORTING case_uuid TYPE sysuuid_x16
                status TYPE zisu_clcase-case_status
                recorded TYPE abap_bool
                step TYPE string
                out TYPE REF TO if_oo_adt_classrun_out
      RETURNING VALUE(passed) TYPE abap_bool.

    METHODS has_state
      IMPORTING case_uuid TYPE sysuuid_x16
                status TYPE zisu_clcase-case_status
                recorded TYPE abap_bool
      RETURNING VALUE(matches_state) TYPE abap_bool.
ENDCLASS.

CLASS zcl_isu_demo_eml IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    IF insert_case( case_uuid = demo_uuid case_number = demo_number ) = abap_true.
      COMMIT WORK.
      out->write( |Demofall { demo_number } angelegt. Status O, Ausbauzählerstand fehlt.| ).
    ELSE.
      out->write( |Demofall { demo_number } existiert bereits.| ).
    ENDIF.

    TRY.
        DATA(test_uuid) = cl_system_uuid=>create_uuid_x16_static( ).
      CATCH cx_uuid_error INTO DATA(uuid_error).
        out->write( |FEHLER bei der Testfall-ID. { uuid_error->get_text( ) }| ).
        RETURN.
    ENDTRY.

    IF insert_case( case_uuid = test_uuid case_number = test_number ) = abap_false.
      out->write( |FEHLER beim Anlegen des separaten Testfalls.| ).
      RETURN.
    ENDIF.
    COMMIT WORK.

    DATA(passed) = run_scenario( case_uuid = test_uuid out = out ).

    ROLLBACK ENTITIES.
    DELETE FROM zisu_clcase WHERE case_uuid = @test_uuid AND case_number = @test_number.
    COMMIT WORK.

    IF passed = abap_true.
      out->write( |EML-Test bestanden.| ).
    ELSE.
      out->write( |EML-Test abgebrochen. Der erste fehlerhafte Schritt steht oben.| ).
    ENDIF.
  ENDMETHOD.

  METHOD insert_case.
    DATA(new_case) = VALUE zisu_clcase(
      client           = sy-mandt
      case_uuid        = case_uuid
      case_number      = case_number
      metering_point   = 'DEMO-MS-001'
      exchange_date    = '20261215'
      removed_meter    = 'DEMO-Z-ALT-001'
      installed_meter  = 'DEMO-Z-NEU-001'
      removal_reading  = 0
      reading_recorded = abap_false
      case_status      = 'O' ).

    GET TIME STAMP FIELD new_case-last_changed_at.
    INSERT zisu_clcase FROM @new_case.
    created = xsdbool( sy-subrc = 0 ).
  ENDMETHOD.

  METHOD run_scenario.
    IF has_state( case_uuid = case_uuid status = 'O' recorded = abap_false ) = abap_false.
      out->write( |FEHLER: Der Testfall startet nicht offen mit dem erwarteten Klärgrund.| ).
      RETURN.
    ENDIF.

    IF expect_close_rejected( case_uuid = case_uuid recorded = abap_false
                              step = `Abschließen ohne Ausbauzählerstand` out = out ) = abap_false.
      RETURN.
    ENDIF.

    MODIFY ENTITIES OF ZI_ISUClarificationCase
      ENTITY ClarificationCase EXECUTE Pruefen FROM VALUE #( ( CaseUUID = case_uuid ) )
      RESULT DATA(missing_result)
      FAILED DATA(missing_failed)
      REPORTED DATA(missing_reported).

    IF missing_failed IS NOT INITIAL OR lines( missing_result ) <> 1
       OR NOT line_exists( missing_reported-ClarificationCase[ CaseUUID = case_uuid ] ).
      out->write( |FEHLER: Prüfen ohne Messwert muss den Fall mit einer Meldung zurückgeben.| ).
      RETURN.
    ENDIF.
    IF commit_and_verify( case_uuid = case_uuid status = 'O' recorded = abap_false
                          step = `Prüfen ohne Ausbauzählerstand` out = out ) = abap_false.
      RETURN.
    ENDIF.

    MODIFY ENTITIES OF ZI_ISUClarificationCase
      ENTITY ClarificationCase EXECUTE Erfassen FROM VALUE #(
        ( CaseUUID = case_uuid %param-ReadingText = '0' ) )
      RESULT DATA(record_result)
      FAILED DATA(record_failed).

    IF record_failed IS NOT INITIAL OR lines( record_result ) <> 1.
      out->write( |FEHLER: Erfassen hat den Messwert 0 abgewiesen.| ).
      RETURN.
    ENDIF.
    IF commit_and_verify( case_uuid = case_uuid status = 'O' recorded = abap_true
                          step = `Ausbauzählerstand 0 erfassen` out = out ) = abap_false.
      RETURN.
    ENDIF.

    IF expect_close_rejected( case_uuid = case_uuid recorded = abap_true
                              step = `Abschließen vor erneuter Prüfung` out = out ) = abap_false.
      RETURN.
    ENDIF.

    MODIFY ENTITIES OF ZI_ISUClarificationCase
      ENTITY ClarificationCase EXECUTE Pruefen FROM VALUE #( ( CaseUUID = case_uuid ) )
      RESULT DATA(check_result)
      FAILED DATA(check_failed).

    IF check_failed IS NOT INITIAL OR lines( check_result ) <> 1.
      out->write( |FEHLER: Prüfen hat den erfassten Messwert abgewiesen.| ).
      RETURN.
    ENDIF.
    IF commit_and_verify( case_uuid = case_uuid status = 'P' recorded = abap_true
                          step = `Erfassten Wert prüfen` out = out ) = abap_false.
      RETURN.
    ENDIF.

    MODIFY ENTITIES OF ZI_ISUClarificationCase
      ENTITY ClarificationCase EXECUTE Abschliessen FROM VALUE #( ( CaseUUID = case_uuid ) )
      RESULT DATA(close_result)
      FAILED DATA(close_failed).

    IF close_failed IS NOT INITIAL OR lines( close_result ) <> 1.
      out->write( |FEHLER: Abschließen hat den geprüften Fall abgewiesen.| ).
      RETURN.
    ENDIF.
    passed = commit_and_verify( case_uuid = case_uuid status = 'C' recorded = abap_true
                                step = `Geprüften Fall abschließen` out = out ).
  ENDMETHOD.

  METHOD expect_close_rejected.
    MODIFY ENTITIES OF ZI_ISUClarificationCase
      ENTITY ClarificationCase EXECUTE Abschliessen FROM VALUE #( ( CaseUUID = case_uuid ) )
      RESULT DATA(result)
      FAILED DATA(failed)
      REPORTED DATA(reported).

    ROLLBACK ENTITIES.

    passed = xsdbool(
      result IS INITIAL
      AND line_exists( failed-ClarificationCase[ CaseUUID = case_uuid
                                                 %fail-cause = if_abap_behv=>cause-unspecific ] )
      AND line_exists( reported-ClarificationCase[ CaseUUID = case_uuid ] )
      AND has_state( case_uuid = case_uuid status = 'O' recorded = recorded ) = abap_true ).

    IF passed = abap_true.
      out->write( |OK: { step } wurde abgewiesen.| ).
    ELSE.
      out->write( |FEHLER: Für { step } fehlt die erwartete RAP-Ablehnung oder der Fallstatus weicht ab.| ).
    ENDIF.
  ENDMETHOD.

  METHOD commit_and_verify.
    COMMIT ENTITIES RESPONSE OF ZI_ISUClarificationCase
      FAILED DATA(save_failed).

    IF sy-subrc <> 0 OR save_failed IS NOT INITIAL.
      out->write( |FEHLER: { step } konnte nicht gespeichert werden.| ).
      RETURN.
    ENDIF.

    passed = has_state( case_uuid = case_uuid status = status recorded = recorded ).
    IF passed = abap_true.
      out->write( |OK: { step }. Gespeicherter Status { status }.| ).
    ELSE.
      out->write( |FEHLER: Nach { step } weichen Status, Zählerstand oder Klärgrund vom erwarteten Wert ab.| ).
    ENDIF.
  ENDMETHOD.

  METHOD has_state.
    SELECT SINGLE FROM ZI_ISUClarificationCase
      FIELDS CaseStatus, ReadingRecorded, RemovalReading, ClarificationReason
      WHERE CaseUUID = @case_uuid
      INTO @DATA(case_data).

    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    DATA(expected_reason) = COND string( WHEN recorded = abap_false THEN missing_reading ).
    matches_state = xsdbool( case_data-CaseStatus = status
                            AND case_data-ReadingRecorded = recorded
                            AND case_data-RemovalReading = 0
                            AND CONV string( case_data-ClarificationReason ) = expected_reason ).
  ENDMETHOD.
ENDCLASS.

