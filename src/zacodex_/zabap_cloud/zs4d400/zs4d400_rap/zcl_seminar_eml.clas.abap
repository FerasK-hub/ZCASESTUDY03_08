CLASS zcl_seminar_eml DEFINITION
  PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.

    TYPES ty_failed TYPE RESPONSE FOR FAILED EARLY zr_seminar_offer.
    TYPES ty_reported TYPE RESPONSE FOR REPORTED EARLY zr_seminar_offer.

    METHODS save_changes
      IMPORTING out       TYPE REF TO if_oo_adt_classrun_out
      RETURNING VALUE(ok) TYPE abap_bool.

    METHODS change_price
      IMPORTING
                out       TYPE REF TO if_oo_adt_classrun_out
                uuid      TYPE sysuuid_x16
                price     TYPE zseminar_offer-daily_price
      RETURNING VALUE(ok) TYPE abap_bool.

    METHODS check_price
      IMPORTING
                out       TYPE REF TO if_oo_adt_classrun_out
                uuid      TYPE sysuuid_x16
                expected  TYPE zseminar_offer-daily_price
      RETURNING VALUE(ok) TYPE abap_bool.

    METHODS check_response
      IMPORTING
                out       TYPE REF TO if_oo_adt_classrun_out
                failed    TYPE ty_failed
                reported  TYPE ty_reported
      RETURNING VALUE(ok) TYPE abap_bool.

ENDCLASS.



CLASS zcl_seminar_eml IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.
    DATA: new_variable_1 TYPE TABLE FOR MAPPED zr_seminar_offer,
          new_variable TYPE TABLE FOR MAPPED zr_seminar_offer.

    MODIFY ENTITIES OF zr_seminar_offer
      ENTITY zrseminaroffer
      CREATE FIELDS (
        OfferId Description Duration
        MaxParticipants DailyPrice CurrencyCode
      )
      WITH VALUE #(
        %is_draft = if_abap_behv=>mk-off

        ( %cid = 'O1'
          OfferId = 'EML001'
          Description = 'ABAP Grundlagen'
          Duration = 2
          MaxParticipants = 10
          DailyPrice = '179.90'
          CurrencyCode = 'EUR' )

        ( %cid = 'O2'
          OfferId = 'EML002'
          Description = 'UI5 Grundlagen'
          Duration = 3
          MaxParticipants = 12
          DailyPrice = '159.50'
          CurrencyCode = 'EUR' )

        ( %cid = 'O3'
          OfferId = 'EML003'
          Description = 'CDS Grundlagen'
          Duration = 1
          MaxParticipants = 15
          DailyPrice = '199.00'
          CurrencyCode = 'EUR' )

        ( %cid = 'O4'
          OfferId = 'EML004'
          Description = 'Loeschtest'
          Duration = 1
          MaxParticipants = 5
          DailyPrice = '99.00'
          CurrencyCode = 'EUR' )
      )
      MAPPED DATA(mapped)
      FAILED DATA(failed)
      REPORTED DATA(reported).

    IF check_response( out = out
                       failed = failed
                       reported = reported ) = abap_false
       OR lines( mapped-zrseminaroffer ) <> 4.
      ROLLBACK ENTITIES.
      RETURN.
    ENDIF.

    IF save_changes( out ) = abap_false.
      RETURN.
    ENDIF.

    new_variable = mapped-zrseminaroffer.
    DATA(uuid_a) = new_variable[ %cid = 'O1' ]-Uuid.
    new_variable_1 = mapped-zrseminaroffer.
    DATA(uuid_d) = new_variable_1[ %cid = 'O4' ]-Uuid.

    " Gespeicherte Angebote lesen
    READ ENTITIES OF zr_seminar_offer
      ENTITY zrseminaroffer
      ALL FIELDS WITH
      VALUE #(
        FOR item IN mapped-zrseminaroffer
        ( Uuid = item-Uuid
          %is_draft = if_abap_behv=>mk-off )
      )
      RESULT DATA(offers)
      FAILED DATA(read_failed)
      REPORTED DATA(read_reported).

    IF check_response( out = out
                       failed = read_failed
                       reported = read_reported ) = abap_false
       OR lines( offers ) <> 4.
      out->write( 'Fehler beim Lesen der Angebote.' ).
      RETURN.
    ENDIF.

    out->write( 'Vier Angebote erfolgreich angelegt.' ).
    out->write( offers ).


**********************************************************************

    " Änderung ohne Speichern
    IF change_price( out = out
                     uuid = uuid_a
                     price = '249.90' ) = abap_false.
      RETURN.
    ENDIF.

    out->write( 'Preis im Transaktionspuffer:' ).

    DATA(buffer_ok) = check_price(
      out = out
      uuid = uuid_a
      expected = '249.90'
    ).

    ROLLBACK ENTITIES.

    IF buffer_ok = abap_false.
      RETURN.
    ENDIF.

    out->write( 'Preis nach dem Rollback:' ).

    IF check_price( out = out
                    uuid = uuid_a
                    expected = '179.90' ) = abap_false.
      RETURN.
    ENDIF.

**********************************************************************

    IF change_price( out = out
                     uuid = uuid_a
                     price = '219.90' ) = abap_false.
      RETURN.
    ENDIF.

    IF save_changes( out ) = abap_false.
      RETURN.
    ENDIF.

    out->write( 'Preis nach dem Commit:' ).

    IF check_price( out = out
                    uuid = uuid_a
                    expected = '219.90' ) = abap_false.
      RETURN.
    ENDIF.

**********************************************************************

    out->write( 'Test mit ungueltigem Tagessatz:' ).

    IF change_price( out = out
                     uuid = uuid_a
                     price = 0 ) = abap_true.

      IF save_changes( out ) = abap_true.
        out->write( 'FEHLER: Ungueltiger Preis gespeichert!' ).
        RETURN.
      ENDIF.

    ENDIF.

    " Alter gültiger Preis muss erhalten bleiben
    IF check_price( out = out
                    uuid = uuid_a
                    expected = '219.90' ) = abap_false.
      RETURN.
    ENDIF.

**********************************************************************

    MODIFY ENTITIES OF zr_seminar_offer
      ENTITY zrseminaroffer
      DELETE FROM VALUE #(
        ( Uuid = uuid_d
          %is_draft = if_abap_behv=>mk-off )
      )
      FAILED DATA(delete_failed)
      REPORTED DATA(delete_reported).

    IF check_response( out = out
                       failed = delete_failed
                       reported = delete_reported ) = abap_false.
      ROLLBACK ENTITIES.
      RETURN.
    ENDIF.

    IF save_changes( out ) = abap_false.
      RETURN.
    ENDIF.

    " Löschung überprüfen
    READ ENTITIES OF zr_seminar_offer
      ENTITY zrseminaroffer
      ALL FIELDS WITH VALUE #(
        ( Uuid = uuid_d
          %is_draft = if_abap_behv=>mk-off )
      )
      RESULT DATA(deleted)
      FAILED DATA(deleted_failed).

    IF deleted IS INITIAL
       AND line_exists(
         deleted_failed-zrseminaroffer[
           %fail-cause = if_abap_behv=>cause-not_found
         ]
       ).

      out->write( 'Angebot EML004 erfolgreich geloescht.' ).

    ELSE.

      out->write( 'Fehler bei der Ueberpruefung der Loeschung.' ).

    ENDIF.

  ENDMETHOD.

  METHOD check_response.

    LOOP AT reported-zrseminaroffer INTO DATA(message).

      IF message-%msg IS BOUND.
        out->write( message-%msg->if_message~get_text( ) ).
      ENDIF.

    ENDLOOP.

    ok = xsdbool( failed-zrseminaroffer IS INITIAL ).

    IF ok = abap_false.
      out->write( failed-zrseminaroffer ).
    ENDIF.

  ENDMETHOD.


  METHOD save_changes.

    COMMIT ENTITIES
      RESPONSE OF zr_seminar_offer
      FAILED DATA(failed_save)
      REPORTED DATA(reported_save).

    DATA(rc) = sy-subrc.

    LOOP AT reported_save-zrseminaroffer INTO DATA(message).

      IF message-%msg IS BOUND.
        out->write( message-%msg->if_message~get_text( ) ).
      ENDIF.

    ENDLOOP.

    IF rc <> 0 OR failed_save-zrseminaroffer IS NOT INITIAL.

      out->write( 'Speicherung fehlgeschlagen.' ).
      out->write( failed_save-zrseminaroffer ).

      " Zustandsmeldungen einer fehlgeschlagenen Validation
      IF rc = 4 AND failed_save-zrseminaroffer IS NOT INITIAL.

        READ ENTITIES OF zr_seminar_offer
          ENTITY zrseminaroffer
          ALL FIELDS WITH CORRESPONDING #(
            failed_save-zrseminaroffer
          )
          RESULT DATA(rejected)
          REPORTED DATA(state_messages).

        LOOP AT state_messages-zrseminaroffer INTO DATA(state).

          IF state-%msg IS BOUND.
            out->write( state-%msg->if_message~get_text( ) ).
          ENDIF.

        ENDLOOP.

      ENDIF.

      ROLLBACK ENTITIES.
      ok = abap_false.

    ELSE.

      ok = abap_true.
      out->write( 'Speicherung erfolgreich.' ).

    ENDIF.

  ENDMETHOD.

  METHOD change_price.

    MODIFY ENTITIES OF zr_seminar_offer
      ENTITY zrseminaroffer
      UPDATE FIELDS ( DailyPrice )
      WITH VALUE #(
        ( Uuid = uuid
          %is_draft = if_abap_behv=>mk-off
          DailyPrice = price )
      )
      FAILED DATA(failed)
      REPORTED DATA(reported).

    ok = check_response(
      out = out
      failed = failed
      reported = reported
    ).

    IF ok = abap_false.
      ROLLBACK ENTITIES.
    ENDIF.

  ENDMETHOD.

  METHOD check_price.

    READ ENTITIES OF zr_seminar_offer
      ENTITY zrseminaroffer
      FIELDS ( DailyPrice )
      WITH VALUE #(
        ( Uuid = uuid
          %is_draft = if_abap_behv=>mk-off )
      )
      RESULT DATA(result)
      FAILED DATA(failed)
      REPORTED DATA(reported).

    IF check_response( out = out
                       failed = failed
                       reported = reported ) = abap_false
       OR lines( result ) <> 1.

      ok = abap_false.
      RETURN.

    ENDIF.

    DATA(actual) = result[ 1 ]-DailyPrice.

    out->write( |Aktueller Preis: { actual } EUR| ).

    ok = xsdbool( actual = expected ).

    IF ok = abap_false.
      out->write( |Fehler: Erwartet wurde { expected } EUR.| ).
    ENDIF.

  ENDMETHOD.



ENDCLASS.
