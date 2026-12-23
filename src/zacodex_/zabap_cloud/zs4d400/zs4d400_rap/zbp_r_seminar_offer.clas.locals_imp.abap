CLASS lhc_zr_seminar_offer DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.
    METHODS:
      get_global_authorizations FOR GLOBAL AUTHORIZATION
        IMPORTING
        REQUEST requested_authorizations FOR ZrSeminarOffer
        RESULT result,
      validateOffer FOR VALIDATE ON SAVE
       keys FOR ZrSeminarOffer~validateOffer.
ENDCLASS.

CLASS lhc_zr_seminar_offer IMPLEMENTATION.
  METHOD get_global_authorizations.
  ENDMETHOD.

  METHOD validateOffer.

    READ ENTITIES OF zr_seminar_offer IN LOCAL MODE
      ENTITY ZrSeminarOffer
      FIELDS ( OfferId Description Duration
               MaxParticipants DailyPrice )
      WITH CORRESPONDING #( keys )
      RESULT DATA(offers).

    LOOP AT offers INTO DATA(offer).

      DATA(invalid) = abap_false.

      " Alte Zustandsmeldungen zurücksetzen
      APPEND VALUE #(
        %tky        = offer-%tky
        %state_area = 'VALIDATE_OFFER'
      ) TO reported-ZrSeminarOffer.

      " Angebotsnummer prüfen
      IF offer-OfferId IS INITIAL.

        invalid = abap_true.

        APPEND VALUE #(
          %tky             = offer-%tky
          %state_area      = 'VALIDATE_OFFER'
          %element-OfferId = if_abap_behv=>mk-on
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text     = 'Angebotsnummer darf nicht leer sein.'
          )
        ) TO reported-ZrSeminarOffer.

      ELSE.

        DATA(duplicate) = abap_false.

        " Aktive Angebote prüfen
        SELECT SINGLE FROM zseminar_offer
          FIELDS uuid
          WHERE offer_id = @offer-OfferId
            AND uuid    <> @offer-Uuid
          INTO @DATA(existing_uuid).

        IF sy-subrc = 0.
          duplicate = abap_true.
        ENDIF.

        " Gespeicherte Entwürfe prüfen
        SELECT SINGLE FROM zd_seminar_offer
          WITH PRIVILEGED ACCESS
          FIELDS Uuid
          WHERE OfferId = @offer-OfferId
            AND Uuid <> @offer-Uuid
          INTO @existing_uuid.

        IF sy-subrc = 0.
          duplicate = abap_true.
        ENDIF.

        " Mehrere Angebote derselben Transaktion prüfen
        LOOP AT offers TRANSPORTING NO FIELDS
          WHERE OfferId = offer-OfferId
            AND Uuid   <> offer-Uuid.

          duplicate = abap_true.
          EXIT.

        ENDLOOP.

        IF duplicate = abap_true.

          invalid = abap_true.

          APPEND VALUE #(
            %tky             = offer-%tky
            %state_area      = 'VALIDATE_OFFER'
            %element-OfferId = if_abap_behv=>mk-on
            %msg = new_message_with_text(
              severity = if_abap_behv_message=>severity-error
              text     = 'Angebotsnummer existiert bereits.'
            )
          ) TO reported-ZrSeminarOffer.

        ENDIF.

      ENDIF.

      " Bezeichnung prüfen
      IF offer-Description IS INITIAL.

        invalid = abap_true.

        APPEND VALUE #(
          %tky                 = offer-%tky
          %state_area          = 'VALIDATE_OFFER'
          %element-Description = if_abap_behv=>mk-on
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text     = 'Bezeichnung darf nicht leer sein.'
          )
        ) TO reported-ZrSeminarOffer.

      ENDIF.

      " Dauer prüfen
      IF offer-Duration < 1 OR offer-Duration > 5.

        invalid = abap_true.

        APPEND VALUE #(
          %tky              = offer-%tky
          %state_area       = 'VALIDATE_OFFER'
          %element-Duration = if_abap_behv=>mk-on
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text     = 'Dauer muss zwischen 1 und 5 Tagen liegen.'
          )
        ) TO reported-ZrSeminarOffer.

      ENDIF.

      " Teilnehmerzahl prüfen
      IF offer-MaxParticipants < 1
         OR offer-MaxParticipants > 20.

        invalid = abap_true.

        APPEND VALUE #(
          %tky                     = offer-%tky
          %state_area              = 'VALIDATE_OFFER'
          %element-MaxParticipants = if_abap_behv=>mk-on
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text     = 'Teilnehmerzahl muss zwischen 1 und 20 liegen.'
          )
        ) TO reported-ZrSeminarOffer.

      ENDIF.

      " Tagessatz prüfen
      IF offer-DailyPrice <= 0.

        invalid = abap_true.

        APPEND VALUE #(
          %tky                = offer-%tky
          %state_area         = 'VALIDATE_OFFER'
          %element-DailyPrice = if_abap_behv=>mk-on
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text     = 'Tagessatz muss größer als null sein.'
          )
        ) TO reported-ZrSeminarOffer.

      ENDIF.

      " Ungültige Instanz vom Speichern ausschließen
      IF invalid = abap_true.

        APPEND VALUE #(
          %tky = offer-%tky
        ) TO failed-ZrSeminarOffer.

      ENDIF.

    ENDLOOP.

  ENDMETHOD.

ENDCLASS.
