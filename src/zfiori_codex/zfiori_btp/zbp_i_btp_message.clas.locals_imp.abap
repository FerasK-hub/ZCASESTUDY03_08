CLASS lhc_InboundMessage DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    TYPES ty_message TYPE STRUCTURE FOR READ RESULT ZI_BTP_Message.
    TYPES ty_failed TYPE RESPONSE FOR FAILED EARLY ZI_BTP_Message.
    TYPES ty_reported TYPE RESPONSE FOR REPORTED EARLY ZI_BTP_Message.
    TYPES ty_action TYPE c LENGTH 1.

    TYPES:
      BEGIN OF ty_message_key,
        SourceSystem      TYPE zbtp_msg-source_system,
        ExternalMessageID TYPE zbtp_msg-external_message_id,
      END OF ty_message_key.

    CONSTANTS:
      status_error     TYPE zbtp_msg-status VALUE 'E',
      status_ready     TYPE zbtp_msg-status VALUE 'R',
      status_processed TYPE zbtp_msg-status VALUE 'S',
      action_receive   TYPE ty_action VALUE 'I',
      action_correct   TYPE ty_action VALUE 'C',
      action_reprocess TYPE ty_action VALUE 'R'.

    METHODS Receive FOR MODIFY
      IMPORTING keys FOR ACTION InboundMessage~Receive RESULT result.

    METHODS CorrectMaterial FOR MODIFY
      IMPORTING keys FOR ACTION InboundMessage~CorrectMaterial RESULT result.

    METHODS Reprocess FOR MODIFY
      IMPORTING keys FOR ACTION InboundMessage~Reprocess RESULT result.

    METHODS get_instance_features FOR INSTANCE FEATURES
      IMPORTING keys REQUEST requested_features FOR InboundMessage RESULT result.

    METHODS validate_input
      IMPORTING input TYPE za_btp_receiveinput
      RETURNING VALUE(error_text) TYPE string.

    METHODS read_message
      IMPORTING message_key TYPE ty_message_key
      EXPORTING message TYPE ty_message
                missing TYPE abap_bool.

    METHODS material_error
      IMPORTING material_ref TYPE zbtp_mat-material_id
      RETURNING VALUE(error_code) TYPE zbtp_msg-last_error_code.

    METHODS process_message
      IMPORTING material_ref TYPE zbtp_mat-material_id
                event_type TYPE zbtp_msg_log-event_type
                create_message TYPE abap_bool DEFAULT abap_false
      EXPORTING error_text TYPE string
      CHANGING message TYPE ty_message.

    METHODS save_change
      IMPORTING message TYPE ty_message
                event TYPE zi_btp_messagelog
                create_message TYPE abap_bool DEFAULT abap_false
      RETURNING VALUE(error_text) TYPE string.

    METHODS reject
      IMPORTING action TYPE ty_action
                text TYPE string
                message_key TYPE ty_message_key OPTIONAL
                cid TYPE string OPTIONAL
                missing TYPE abap_bool DEFAULT abap_false
      CHANGING failed_response TYPE ty_failed
               reported_response TYPE ty_reported.
ENDCLASS.

CLASS lhc_InboundMessage IMPLEMENTATION.
  METHOD Receive.
    LOOP AT keys INTO DATA(request).
      DATA(error_text) = validate_input( CORRESPONDING #( request-%param ) ).
      DATA(request_cid) = CONV string( request-%cid ).
      IF error_text IS NOT INITIAL.
        reject( EXPORTING action = action_receive text = error_text cid = request_cid
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      DATA(incoming) = CORRESPONDING ty_message( request-%param ).
      DATA(message_key) = CORRESPONDING ty_message_key( incoming ).
      " Der lokale Read berücksichtigt auch einen früheren Eingang in derselben LUW.
      read_message( EXPORTING message_key = message_key
                    IMPORTING message = DATA(message) missing = DATA(missing) ).

      IF message-SourceSystem IS NOT INITIAL.
        IF message-DeliveryRef <> incoming-DeliveryRef
           OR message-OriginalMaterialRef <> incoming-OriginalMaterialRef
           OR message-QuantityInPieces <> incoming-QuantityInPieces.
          reject(
            EXPORTING action = action_receive cid = request_cid
                      text = `KEY_CONFLICT: Die Kennung wurde bereits mit anderen Originaldaten empfangen.`
            CHANGING failed_response = failed reported_response = reported ).
          CONTINUE.
        ENDIF.

        APPEND VALUE #( %cid = request-%cid
                        %param = VALUE #( SourceSystem      = message_key-SourceSystem
                                          ExternalMessageID = message_key-ExternalMessageID
                                          ReceiptCode       = 'DUPLICATE' ) ) TO result.
        CONTINUE.
      ENDIF.

      IF missing = abap_false.
        reject( EXPORTING action = action_receive cid = request_cid
                          text = `READ_FAILED: Die Eingangsmeldung konnte nicht geprüft werden.`
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      message = incoming.
      process_message(
        EXPORTING material_ref = message-OriginalMaterialRef
                  event_type = 'RECEIVE_PROCESS' create_message = abap_true
        IMPORTING error_text = error_text
        CHANGING message = message ).

      IF error_text IS NOT INITIAL.
        reject( EXPORTING action = action_receive cid = request_cid text = error_text
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      APPEND VALUE #( %cid = request-%cid
                      %param = VALUE #( SourceSystem      = message_key-SourceSystem
                                        ExternalMessageID = message_key-ExternalMessageID
                                        ReceiptCode       = 'ACCEPTED' ) ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD CorrectMaterial.
    LOOP AT keys INTO DATA(request).
      DATA(message_key) = CORRESPONDING ty_message_key( request-%tky ).
      read_message( EXPORTING message_key = message_key
                    IMPORTING message = DATA(message) missing = DATA(missing) ).

      IF message-SourceSystem IS INITIAL.
        reject( EXPORTING action = action_correct message_key = message_key missing = missing
                          text = `Die Meldung konnte nicht gelesen werden.`
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      IF message-Status <> status_error.
        reject( EXPORTING action = action_correct message_key = message_key
                          text = `Eine Materialkorrektur ist im Status Fehlerhaft möglich.`
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      DATA(new_material) = request-%param-NewMaterialID.
      IF new_material IS INITIAL OR material_error( new_material ) IS NOT INITIAL.
        reject( EXPORTING action = action_correct message_key = message_key
                          text = `Wähle ein vorhandenes, aktives Material.`
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      DATA(event) = VALUE zi_btp_messagelog(
        EventType      = 'MATERIAL_CORRECTED'
        Outcome        = 'SUCCESS'
        OldMaterialRef = COND #( WHEN message-CorrectedMaterialID IS INITIAL
                                 THEN message-OriginalMaterialRef
                                 ELSE message-CorrectedMaterialID )
        NewMaterialRef = new_material ).

      message-CorrectedMaterialID = new_material.
      message-Status = status_ready.
      CLEAR message-LastErrorCode.
      message-LastEventNo += 1.

      DATA(error_text) = save_change( message = message event = event ).
      IF error_text IS NOT INITIAL.
        reject( EXPORTING action = action_correct message_key = message_key
                          text = error_text
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      read_message( EXPORTING message_key = message_key IMPORTING message = message ).
      IF message-SourceSystem IS INITIAL.
        reject( EXPORTING action = action_correct message_key = message_key
                          text = `READ_FAILED: Die korrigierte Meldung konnte nicht gelesen werden.`
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      APPEND VALUE #( %tky = request-%tky %param = CORRESPONDING #( message ) ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD Reprocess.
    LOOP AT keys INTO DATA(request).
      DATA(message_key) = CORRESPONDING ty_message_key( request-%tky ).
      read_message( EXPORTING message_key = message_key
                    IMPORTING message = DATA(message) missing = DATA(missing) ).

      IF message-SourceSystem IS INITIAL.
        reject( EXPORTING action = action_reprocess message_key = message_key missing = missing
                          text = `Die Meldung konnte nicht gelesen werden.`
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      IF message-Status <> status_ready.
        reject( EXPORTING action = action_reprocess message_key = message_key
                          text = `Die Meldung ist nicht zur Wiederverarbeitung bereit.`
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      process_message(
        EXPORTING material_ref = message-CorrectedMaterialID event_type = 'REPROCESS'
        IMPORTING error_text = DATA(error_text)
        CHANGING message = message ).

      IF error_text IS NOT INITIAL.
        reject( EXPORTING action = action_reprocess message_key = message_key text = error_text
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      read_message( EXPORTING message_key = message_key IMPORTING message = message ).
      IF message-SourceSystem IS INITIAL.
        reject( EXPORTING action = action_reprocess message_key = message_key
                          text = `READ_FAILED: Die bearbeitete Meldung konnte nicht gelesen werden.`
                CHANGING failed_response = failed reported_response = reported ).
        CONTINUE.
      ENDIF.

      APPEND VALUE #( %tky = request-%tky %param = CORRESPONDING #( message ) ) TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_instance_features.
    READ ENTITIES OF ZI_BTP_Message IN LOCAL MODE
      ENTITY InboundMessage
        FIELDS ( Status ) WITH CORRESPONDING #( keys )
        RESULT DATA(messages)
      FAILED failed
      REPORTED reported.

    result = VALUE #(
      FOR message IN messages
      ( %tky = message-%tky
        %features-%action-CorrectMaterial = COND #(
          WHEN message-Status = status_error THEN if_abap_behv=>fc-o-enabled
          ELSE if_abap_behv=>fc-o-disabled )
        %features-%action-Reprocess = COND #(
          WHEN message-Status = status_ready THEN if_abap_behv=>fc-o-enabled
          ELSE if_abap_behv=>fc-o-disabled ) ) ).
  ENDMETHOD.

  METHOD validate_input.
    IF NOT matches( val = input-SourceSystem pcre = `[A-Z0-9_-]{1,12}` )
       OR NOT matches( val = input-ExternalMessageID pcre = `[A-Z0-9_-]{1,40}` ).
      error_text = `INVALID_PAYLOAD: Prüfe Quellsystem und externe Meldungs-ID.`.
    ELSEIF strlen( input-DeliveryRef ) > 35
       OR NOT matches( val = input-DeliveryRef pcre = `\S(?:.*\S)?` ).
      error_text = `INVALID_PAYLOAD: Die Lieferreferenz muss 1 bis 35 Zeichen enthalten.`.
    ELSEIF strlen( input-OriginalMaterialRef ) > 40
       OR NOT matches( val = input-OriginalMaterialRef pcre = `\S(?:.*\S)?` ).
      error_text = `INVALID_PAYLOAD: Die Materialreferenz muss 1 bis 40 Zeichen enthalten.`.
    ELSEIF input-QuantityInPieces <= 0.
      error_text = `INVALID_PAYLOAD: Die Stückzahl muss positiv sein.`.
    ENDIF.
  ENDMETHOD.

  METHOD read_message.
    CLEAR: message, missing.
    READ ENTITIES OF ZI_BTP_Message IN LOCAL MODE
      ENTITY InboundMessage
        ALL FIELDS WITH VALUE #( ( %key = CORRESPONDING #( message_key ) ) )
        RESULT DATA(messages)
      FAILED DATA(read_failed).

    IF messages IS NOT INITIAL.
      message = messages[ 1 ].
      " Der Status im RAP-Puffer kann dem berechneten Text der Datenbank voraus sein.
      message-StatusText = SWITCH #(
        message-Status
        WHEN status_error     THEN 'Fehlerhaft'
        WHEN status_ready     THEN 'Bereit'
        WHEN status_processed THEN 'Verarbeitet'
        ELSE                       'Unbekannt' ).
    ELSE.
      missing = xsdbool( line_exists(
        read_failed-InboundMessage[ %fail-cause = if_abap_behv=>cause-not_found ] ) ).
    ENDIF.
  ENDMETHOD.

  METHOD material_error.
    SELECT SINGLE is_active FROM zbtp_mat
      WHERE material_id = @material_ref
      INTO @DATA(is_active).

    IF sy-subrc <> 0.
      error_code = 'UNKNOWN_MATERIAL'.
    ELSEIF is_active <> abap_true.
      error_code = 'INACTIVE_MATERIAL'.
    ENDIF.
  ENDMETHOD.

  METHOD process_message.
    message-LastErrorCode = material_error( material_ref ).
    message-LastEventNo += 1.
    message-Status = COND #( WHEN message-LastErrorCode IS INITIAL
                            THEN status_processed ELSE status_error ).

    DATA(event) = VALUE zi_btp_messagelog(
      EventType       = event_type
      Outcome         = COND #( WHEN message-Status = status_processed
                                THEN 'SUCCESS' ELSE 'ERROR' )
      ErrorCode       = message-LastErrorCode
      UsedMaterialRef = material_ref ).

    error_text = save_change( message = message event = event create_message = create_message ).
  ENDMETHOD.

  METHOD save_change.
    DATA new_messages TYPE TABLE FOR CREATE ZI_BTP_Message.
    DATA changed_messages TYPE TABLE FOR UPDATE ZI_BTP_Message.
    DATA new_history TYPE TABLE FOR CREATE ZI_BTP_Message\_History.
    DATA new_results TYPE TABLE FOR CREATE ZI_BTP_Message\_Result.
    DATA event_at TYPE zbtp_msg_log-event_at.
    GET TIME STAMP FIELD event_at.

    IF create_message = abap_true.
      APPEND VALUE #( %cid                = 'Message'
                      SourceSystem       = message-SourceSystem
                      ExternalMessageID  = message-ExternalMessageID
                      DeliveryRef        = message-DeliveryRef
                      OriginalMaterialRef = message-OriginalMaterialRef
                      QuantityInPieces   = message-QuantityInPieces
                      Status             = message-Status
                      LastErrorCode      = message-LastErrorCode
                      LastEventNo        = message-LastEventNo ) TO new_messages.
    ELSE.
      APPEND VALUE #( %tky                = message-%tky
                      CorrectedMaterialID = message-CorrectedMaterialID
                      Status              = message-Status
                      LastErrorCode       = message-LastErrorCode
                      LastEventNo         = message-LastEventNo ) TO changed_messages.
    ENDIF.

    APPEND INITIAL LINE TO new_history ASSIGNING FIELD-SYMBOL(<history>).
    IF create_message = abap_true.
      <history>-%cid_ref = 'Message'.
    ELSE.
      <history>-%tky = message-%tky.
    ENDIF.
    <history>-%target = VALUE #(
      ( %cid            = 'Event'
        EventNo         = message-LastEventNo
        EventType       = event-EventType
        EventAt         = event_at
        EventBy         = cl_abap_context_info=>get_user_technical_name( )
        Outcome         = event-Outcome
        ErrorCode       = event-ErrorCode
        UsedMaterialRef = event-UsedMaterialRef
        OldMaterialRef  = event-OldMaterialRef
        NewMaterialRef  = event-NewMaterialRef ) ).

    IF message-Status = status_processed.
      APPEND INITIAL LINE TO new_results ASSIGNING FIELD-SYMBOL(<processed>).
      IF create_message = abap_true.
        <processed>-%cid_ref = 'Message'.
      ELSE.
        <processed>-%tky = message-%tky.
      ENDIF.
      <processed>-%target = VALUE #(
        ( %cid             = 'Result'
          DeliveryRef      = message-DeliveryRef
          MaterialID       = event-UsedMaterialRef
          QuantityInPieces = message-QuantityInPieces
          ProcessedAt      = event_at ) ).
    ENDIF.

    MODIFY ENTITIES OF ZI_BTP_Message IN LOCAL MODE
      ENTITY InboundMessage
        CREATE FIELDS ( SourceSystem ExternalMessageID DeliveryRef OriginalMaterialRef
                        QuantityInPieces Status LastErrorCode LastEventNo )
          WITH new_messages
        UPDATE FIELDS ( CorrectedMaterialID Status LastErrorCode LastEventNo )
          WITH changed_messages
        CREATE BY \_History FIELDS ( EventNo EventType EventAt EventBy Outcome ErrorCode
                                     UsedMaterialRef OldMaterialRef NewMaterialRef )
          WITH new_history
        CREATE BY \_Result FIELDS ( DeliveryRef MaterialID QuantityInPieces ProcessedAt )
          WITH new_results
      FAILED DATA(write_failed)
      REPORTED DATA(write_reported).

    IF write_failed IS INITIAL.
      RETURN.
    ENDIF.

    " Bei gleichzeitiger Neuanlage entscheidet die Managed-RAP-Schlüsselprüfung.
    " Der nächste Aufruf vergleicht nach dem Rollback erneut die Originaldaten.
    IF create_message = abap_true
       AND ( line_exists( write_failed-InboundMessage[
               %cid = 'Message' %fail-cause = if_abap_behv=>cause-conflict ] )
          OR line_exists( write_failed-InboundMessage[
               %cid = 'Message' %fail-cause = if_abap_behv=>cause-locked ] ) ).
      error_text = `BUSY: Meldungsschlüssel parallel beansprucht. Dieselbe Meldung erneut senden.`.
      RETURN.
    ENDIF.

    " Der Aufrufer rollt die gesamte LUW zurück, wenn eine Teiloperation fehlschlägt.
    error_text = `WRITE_FAILED: RAP konnte die Änderungen nicht vormerken.`.
    LOOP AT write_reported-InboundMessage INTO DATA(root_message).
      IF root_message-%msg IS BOUND.
        error_text = |{ error_text } { root_message-%msg->if_message~get_text( ) }|.
      ENDIF.
    ENDLOOP.
    LOOP AT write_reported-MessageLog INTO DATA(log_message).
      IF log_message-%msg IS BOUND.
        error_text = |{ error_text } { log_message-%msg->if_message~get_text( ) }|.
      ENDIF.
    ENDLOOP.
    LOOP AT write_reported-ProcessingResult INTO DATA(result_message).
      IF result_message-%msg IS BOUND.
        error_text = |{ error_text } { result_message-%msg->if_message~get_text( ) }|.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD reject.
    DATA failure LIKE LINE OF failed_response-InboundMessage.
    DATA message LIKE LINE OF reported_response-InboundMessage.

    failure-%cid = cid.
    failure-%tky = CORRESPONDING #( message_key ).
    failure-%fail-cause = COND #( WHEN missing = abap_true THEN if_abap_behv=>cause-not_found
                                  ELSE if_abap_behv=>cause-unspecific ).

    CASE action.
      WHEN action_receive.
        failure-%op-%action-Receive = if_abap_behv=>mk-on.
        message-%op-%action-Receive = if_abap_behv=>mk-on.
      WHEN action_correct.
        failure-%op-%action-CorrectMaterial = if_abap_behv=>mk-on.
        message-%op-%action-CorrectMaterial = if_abap_behv=>mk-on.
      WHEN action_reprocess.
        failure-%op-%action-Reprocess = if_abap_behv=>mk-on.
        message-%op-%action-Reprocess = if_abap_behv=>mk-on.
    ENDCASE.

    APPEND failure TO failed_response-InboundMessage.

    message-%cid = cid.
    message-%tky = CORRESPONDING #( message_key ).
    message-%msg = new_message_with_text(
      severity = if_abap_behv_message=>severity-error text = text ).
    APPEND message TO reported_response-InboundMessage.
  ENDMETHOD.
ENDCLASS.

