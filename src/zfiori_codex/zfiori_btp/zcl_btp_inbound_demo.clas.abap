CLASS zcl_btp_inbound_demo DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    CONSTANTS prepare_fiori_only TYPE abap_bool VALUE abap_true.

    TYPES ty_message_key TYPE STRUCTURE FOR KEY OF ZI_BTP_Message.
    TYPES ty_failed TYPE RESPONSE FOR FAILED EARLY ZI_BTP_Message.
    TYPES ty_reported TYPE RESPONSE FOR REPORTED EARLY ZI_BTP_Message.

    METHODS receive
      IMPORTING out TYPE REF TO if_oo_adt_classrun_out
                payload TYPE za_btp_receiveinput
                expected_code TYPE za_btp_receiveresult-receiptcode
      RETURNING VALUE(ok) TYPE abap_bool.

    METHODS finish_action
      IMPORTING out TYPE REF TO if_oo_adt_classrun_out
                action_name TYPE string
                failed TYPE ty_failed
                reported TYPE ty_reported
                valid_result TYPE abap_bool
      RETURNING VALUE(ok) TYPE abap_bool.

    METHODS commit_step
      IMPORTING out TYPE REF TO if_oo_adt_classrun_out
                action_name TYPE string
      RETURNING VALUE(ok) TYPE abap_bool.

    METHODS action_messages
      IMPORTING reported TYPE ty_reported
      RETURNING VALUE(messages) TYPE string_table.

    METHODS verify_state
      IMPORTING out TYPE REF TO if_oo_adt_classrun_out
                payload TYPE za_btp_receiveinput
                expected_status TYPE zbtp_msg-status
                expected_material TYPE zbtp_mat-material_id OPTIONAL
      RETURNING VALUE(ok) TYPE abap_bool.
ENDCLASS.

CLASS zcl_btp_inbound_demo IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    TRY.
        DATA(run_id) = cl_system_uuid=>create_uuid_c32_static( ).
      CATCH cx_uuid_error INTO DATA(uuid_error).
        out->write( |FEHLER beim Erzeugen der Demo-Kennung: { uuid_error->get_text( ) }| ).
        RETURN.
    ENDTRY.

    DATA(payload) = VALUE za_btp_receiveinput(
      SourceSystem        = 'WMS01'
      ExternalMessageID   = |EXT-{ run_id }|
      DeliveryRef         = |DL-{ run_id }|
      OriginalMaterialRef = |MAT-404-{ run_id }|
      QuantityInPieces    = 5 ).
    DATA(message_key) = CORRESPONDING ty_message_key( payload ).
    DATA(material) = VALUE zbtp_mat(
      material_id          = |MAT-100-{ run_id }|
      material_description = 'Integrationsmonitor: aktives Demo-Material'
      is_active            = abap_true ).

    " Der Demo-Stammsatz erhält eine eigene LUW vor den RAP-Aufrufen.
    INSERT zbtp_mat FROM @material.
    IF sy-subrc <> 0.
      out->write( |FEHLER: Demo-Material { material-material_id } konnte nicht angelegt werden.| ).
      RETURN.
    ENDIF.
    COMMIT WORK.

    out->write( |Meldung { payload-SourceSystem } / { payload-ExternalMessageID }| ).
    out->write( |Originalmaterial { payload-OriginalMaterialRef }, Zielmaterial { material-material_id }| ).

    IF receive( out = out payload = payload expected_code = 'ACCEPTED' ) = abap_false
       OR verify_state( out = out payload = payload expected_status = 'E' ) = abap_false.
      RETURN.
    ENDIF.
    out->write( `OK 1/5: Eingang gespeichert, unbekanntes Material protokolliert.` ).

    IF prepare_fiori_only = abap_true.
      out->write( `Fiori-Testdaten bereit. Die Meldung ist im Status E und kann in der App korrigiert werden.` ).
      RETURN.
    ENDIF.

    MODIFY ENTITIES OF ZI_BTP_Message
      ENTITY InboundMessage
        EXECUTE CorrectMaterial FROM VALUE #(
          ( %key = message_key %param-NewMaterialID = material-material_id ) )
        RESULT DATA(correction_result)
      FAILED DATA(correction_failed)
      REPORTED DATA(correction_reported).

    DATA correction LIKE LINE OF correction_result.
    correction = VALUE #( correction_result[ 1 ] OPTIONAL ).
    IF finish_action(
         out = out action_name = 'CorrectMaterial'
         failed = correction_failed reported = correction_reported
         valid_result = xsdbool( lines( correction_result ) = 1
                                AND correction-%param-Status = 'R'
                                AND correction-%param-CorrectedMaterialID = material-material_id ) ) = abap_false
       OR verify_state( out = out payload = payload expected_status = 'R'
                        expected_material = material-material_id ) = abap_false.
      RETURN.
    ENDIF.
    out->write( `OK 2/5: Materialkorrektur gespeichert, Meldung bereit.` ).

    MODIFY ENTITIES OF ZI_BTP_Message
      ENTITY InboundMessage
        EXECUTE Reprocess FROM VALUE #( ( %key = message_key ) )
        RESULT DATA(reprocess_result)
      FAILED DATA(reprocess_failed)
      REPORTED DATA(reprocess_reported).

    DATA reprocessed LIKE LINE OF reprocess_result.
    reprocessed = VALUE #( reprocess_result[ 1 ] OPTIONAL ).
    IF finish_action(
         out = out action_name = 'Reprocess'
         failed = reprocess_failed reported = reprocess_reported
         valid_result = xsdbool( lines( reprocess_result ) = 1
                                AND reprocessed-%param-Status = 'S' ) ) = abap_false
       OR verify_state( out = out payload = payload expected_status = 'S'
                        expected_material = material-material_id ) = abap_false.
      RETURN.
    ENDIF.
    out->write( `OK 3/5: Wiederverarbeitung erfolgreich, ein Ergebnis gespeichert.` ).

    IF receive( out = out payload = payload expected_code = 'DUPLICATE' ) = abap_false
       OR verify_state( out = out payload = payload expected_status = 'S'
                        expected_material = material-material_id ) = abap_false.
      RETURN.
    ENDIF.
    out->write( `OK 4/5: Identische Originalmeldung ergibt DUPLICATE.` ).

    DATA(conflicting_payload) = payload.
    conflicting_payload-QuantityInPieces += 1.
    IF receive( out = out payload = conflicting_payload expected_code = 'KEY_CONFLICT' ) = abap_false
       OR verify_state( out = out payload = payload expected_status = 'S'
                        expected_material = material-material_id ) = abap_false.
      RETURN.
    ENDIF.
    out->write( `OK 5/5: Geänderte Menge unter derselben ID ergibt KEY_CONFLICT.` ).
    out->write( `Demo bestanden: Status S, drei Historieneinträge, ein Ergebnis für fünf Stück.` ).
  ENDMETHOD.

  METHOD receive.
    CONSTANTS request_cid TYPE c LENGTH 7 VALUE 'RECEIVE'.
    DATA(message_key) = CORRESPONDING ty_message_key( payload ).

    MODIFY ENTITIES OF ZI_BTP_Message
      ENTITY InboundMessage
        EXECUTE Receive FROM VALUE #( ( %cid = request_cid %param = payload ) )
        RESULT DATA(receipts)
      FAILED DATA(failed)
      REPORTED DATA(reported).

    IF expected_code = 'KEY_CONFLICT'.
      ROLLBACK ENTITIES.

      DATA(messages) = action_messages( reported ).
      IF line_exists( failed-InboundMessage[ %cid = request_cid ] ) AND receipts IS INITIAL.
        LOOP AT messages INTO DATA(text).
          IF text CP 'KEY_CONFLICT:*'.
            ok = abap_true.
            EXIT.
          ENDIF.
        ENDLOOP.
      ENDIF.
      IF ok = abap_false.
        out->write( `FEHLER Receive: Erwartet wurde die Ablehnung KEY_CONFLICT.` ).
        out->write( messages ).
        out->write( failed ).
        out->write( receipts ).
      ENDIF.
    ELSE.
      DATA receipt LIKE LINE OF receipts.
      receipt = VALUE #( receipts[ 1 ] OPTIONAL ).
      DATA(valid_result) = xsdbool(
        lines( receipts ) = 1
        AND receipt-%cid = request_cid
        AND receipt-%param-ReceiptCode = expected_code
        AND receipt-%param-SourceSystem = message_key-SourceSystem
        AND receipt-%param-ExternalMessageID = message_key-ExternalMessageID ).

      " Auch nach DUPLICATE folgt ein Commit, damit der Test unerwartete Änderungen erkennt.
      ok = finish_action( out = out action_name = |Receive ({ expected_code })|
                          failed = failed reported = reported valid_result = valid_result ).
      IF ok = abap_false AND receipts IS NOT INITIAL.
        out->write( receipts ).
      ENDIF.
    ENDIF.

  ENDMETHOD.

  METHOD finish_action.
    IF failed IS NOT INITIAL OR valid_result = abap_false.
      ROLLBACK ENTITIES.
      out->write( |FEHLER { action_name }: Aktion fehlgeschlagen oder unerwartete Rückgabe.| ).
      out->write( action_messages( reported ) ).
      out->write( failed ).
      RETURN.
    ENDIF.

    ok = commit_step( out = out action_name = action_name ).
  ENDMETHOD.

  METHOD commit_step.
    COMMIT ENTITIES RESPONSE OF ZI_BTP_Message
      FAILED DATA(save_failed)
      REPORTED DATA(save_reported).
    DATA(commit_rc) = sy-subrc.

    IF commit_rc = 0 AND save_failed IS INITIAL.
      ok = abap_true.
      RETURN.
    ENDIF.

    ROLLBACK ENTITIES.
    out->write( |FEHLER { action_name }: RAP-Speicherung fehlgeschlagen, SY-SUBRC = { commit_rc }.| ).
    LOOP AT save_reported-InboundMessage INTO DATA(entry).
      IF entry-%msg IS BOUND.
        out->write( entry-%msg->if_message~get_text( ) ).
      ENDIF.
    ENDLOOP.
    out->write( save_failed ).
  ENDMETHOD.

  METHOD action_messages.
    LOOP AT reported-InboundMessage INTO DATA(entry).
      IF entry-%msg IS BOUND.
        APPEND entry-%msg->if_message~get_text( ) TO messages.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD verify_state.
    DATA(message_key) = CORRESPONDING ty_message_key( payload ).

    READ ENTITIES OF ZI_BTP_Message
      ENTITY InboundMessage
        ALL FIELDS WITH VALUE #( ( %key = message_key ) )
        RESULT DATA(messages)
      ENTITY InboundMessage BY \_History
        ALL FIELDS WITH VALUE #( ( %key = message_key ) )
        RESULT DATA(history)
      ENTITY InboundMessage BY \_Result
        ALL FIELDS WITH VALUE #( ( %key = message_key ) )
        RESULT DATA(processing_results)
      FAILED DATA(read_failed)
      REPORTED DATA(read_reported).

    IF read_failed IS NOT INITIAL OR lines( messages ) <> 1.
      out->write( `FEHLER: Die gespeicherte Meldung konnte nicht eindeutig gelesen werden.` ).
      out->write( action_messages( read_reported ) ).
      out->write( read_failed ).
      RETURN.
    ENDIF.

    DATA(expected_event_count) = SWITCH i( expected_status WHEN 'E' THEN 1 WHEN 'R' THEN 2 ELSE 3 ).
    DATA(expected_result_count) = COND i( WHEN expected_status = 'S' THEN 1 ELSE 0 ).
    DATA(expected_error) = COND zbtp_msg-last_error_code(
      WHEN expected_status = 'E' THEN 'UNKNOWN_MATERIAL' ).
    DATA(message) = messages[ 1 ].
    DATA(original_material) = CONV zbtp_msg-original_material_ref( payload-OriginalMaterialRef ).
    DATA(delivery_ref) = CONV zbtp_msg-delivery_ref( payload-DeliveryRef ).

    IF message-Status <> expected_status
       OR message-LastErrorCode <> expected_error
       OR message-LastEventNo <> expected_event_count
       OR message-DeliveryRef <> delivery_ref
       OR message-OriginalMaterialRef <> original_material
       OR message-CorrectedMaterialID <> expected_material
       OR message-QuantityInPieces <> payload-QuantityInPieces
       OR lines( history ) <> expected_event_count
       OR lines( processing_results ) <> expected_result_count.
      out->write( |FEHLER: Gespeicherter Zustand für erwarteten Status { expected_status } stimmt nicht.| ).
      out->write( messages ).
      out->write( history ).
      out->write( processing_results ).
      RETURN.
    ENDIF.

    DATA first_event LIKE LINE OF history.
    DATA correction LIKE LINE OF history.
    DATA reprocess_event LIKE LINE OF history.
    first_event = VALUE #( history[ EventNo = 1 ] OPTIONAL ).
    correction = VALUE #( history[ EventNo = 2 ] OPTIONAL ).
    reprocess_event = VALUE #( history[ EventNo = 3 ] OPTIONAL ).
    IF first_event-EventType <> 'RECEIVE_PROCESS' OR first_event-Outcome <> 'ERROR'
       OR first_event-ErrorCode <> 'UNKNOWN_MATERIAL'
       OR first_event-UsedMaterialRef <> original_material
       OR ( expected_event_count >= 2
            AND ( correction-EventType <> 'MATERIAL_CORRECTED' OR correction-Outcome <> 'SUCCESS'
                  OR correction-OldMaterialRef <> original_material
                  OR correction-NewMaterialRef <> expected_material ) )
       OR ( expected_event_count = 3
            AND ( reprocess_event-EventType <> 'REPROCESS' OR reprocess_event-Outcome <> 'SUCCESS'
                  OR reprocess_event-UsedMaterialRef <> expected_material ) ).
      out->write( `FEHLER: Die Historie enthält unerwartete Verarbeitungsdaten.` ).
      out->write( history ).
      RETURN.
    ENDIF.

    IF expected_result_count = 1.
      DATA(processing_result) = processing_results[ 1 ].
      IF processing_result-MaterialID <> expected_material
         OR processing_result-DeliveryRef <> delivery_ref
         OR processing_result-QuantityInPieces <> payload-QuantityInPieces.
        out->write( `FEHLER: Material, Lieferreferenz oder Menge im Ergebnis weichen ab.` ).
        out->write( processing_result ).
        RETURN.
      ENDIF.
    ENDIF.

    ok = abap_true.
  ENDMETHOD.
ENDCLASS.

