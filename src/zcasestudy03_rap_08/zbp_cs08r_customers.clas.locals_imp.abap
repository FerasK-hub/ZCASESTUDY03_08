" Nummerierung, E-Mail-Validierung und Ortsbestimmung mit Side Effects.


CLASS lcx_cs08_rap_numbering DEFINITION
  INHERITING FROM cx_no_check
  FINAL.

  PUBLIC SECTION.
    DATA error_text TYPE string READ-ONLY.

    METHODS constructor
      IMPORTING
        iv_text  TYPE string
        previous TYPE REF TO cx_root OPTIONAL.
ENDCLASS.

CLASS lcx_cs08_rap_numbering IMPLEMENTATION.
  METHOD constructor.
    super->constructor( previous = previous ).
    error_text = iv_text.
  ENDMETHOD.
ENDCLASS.


CLASS lhc_zcs08r_customers DEFINITION
  INHERITING FROM cl_abap_behavior_handler.

  PRIVATE SECTION.

    TYPES tt_customer_keys TYPE TABLE FOR READ IMPORT zcs08r_customers.
    TYPES tt_customer_messages TYPE TABLE FOR REPORTED EARLY zcs08r_customers.

    TYPES tt_order_sales_customers
    TYPE TABLE FOR READ RESULT zcs08r_customers.
    TYPES ty_order_sales_customer
    TYPE LINE OF tt_order_sales_customers.

    METHODS setCityOnModify FOR DETERMINE ON MODIFY
      IMPORTING keys FOR zcs08r_customers~setCityOnModify.

    METHODS setCityOnSave FOR DETERMINE ON SAVE
      IMPORTING keys FOR zcs08r_customers~setCityOnSave.

    METHODS completeCity
      IMPORTING
                it_keys            TYPE tt_customer_keys
                iv_report_unknown  TYPE abap_bool
      RETURNING VALUE(rt_messages) TYPE tt_customer_messages.

    METHODS validateEmail FOR VALIDATE ON SAVE
      IMPORTING keys FOR zcs08r_customers~validateEmail.
    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      keys REQUEST requested_authorizations
      FOR zcs08r_customers RESULT result.

    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      REQUEST requested_authorizations
      FOR zcs08r_customers RESULT result.



    METHODS calcSalesOnModify FOR DETERMINE ON MODIFY
      IMPORTING keys FOR zcs08r_customers~calcSalesOnModify.

    METHODS calcSalesOnSave FOR DETERMINE ON SAVE
      IMPORTING keys FOR zcs08r_customers~calcSalesOnSave.

    METHODS validateConversion FOR VALIDATE ON SAVE
      IMPORTING keys FOR zcs08r_customers~validateConversion.
    METHODS cancelOrders FOR MODIFY
       keys FOR ACTION zcs08r_customers~cancelOrders RESULT result.
    METHODS showStatistics FOR MODIFY
       keys FOR ACTION zcs08r_customers~showStatistics.


    METHODS updateSalesFromOrders FOR DETERMINE ON SAVE
       keys FOR zcs08r_customers~updateSalesFromOrders.

    METHODS validateOrderSales FOR VALIDATE ON SAVE
       keys FOR zcs08r_customers~validateOrderSales.

    METHODS getOrderSalesTotal
      IMPORTING is_customer TYPE ty_order_sales_customer
      EXPORTING ev_total    TYPE decfloat34
                ev_error    TYPE string.

    METHODS completeSales
      IMPORTING it_keys            TYPE tt_customer_keys
      RETURNING VALUE(rt_messages) TYPE tt_customer_messages.


ENDCLASS.

CLASS lhc_zcs08r_customers IMPLEMENTATION.


  METHOD calcSalesOnModify.
    DATA(lt_messages) = completeSales( CORRESPONDING #( keys ) ).
    reported-zcs08r_customers = CORRESPONDING #(
      BASE ( reported-zcs08r_customers ) lt_messages ).
  ENDMETHOD.

  METHOD calcSalesOnSave.
    DATA(lt_messages) = completeSales( CORRESPONDING #( keys ) ).
    reported-zcs08r_customers = CORRESPONDING #(
      BASE ( reported-zcs08r_customers ) lt_messages ).
  ENDMETHOD.

  METHOD completeSales.
    READ ENTITIES OF zcs08r_customers IN LOCAL MODE
      ENTITY zcs08r_customers
        FIELDS ( SalesVolume Currency CurrencyTarget ChangeRateDate SalesVolumeTarget )
        WITH CORRESPONDING #( it_keys )
        RESULT DATA(lt_customers).

    DATA lt_updates TYPE TABLE FOR UPDATE zcs08r_customers.

    LOOP AT lt_customers INTO DATA(ls_customer).
      DATA(ls_conversion) = zcl_cs08_currency=>convert(
        iv_amount = ls_customer-SalesVolume
        iv_source = ls_customer-Currency
        iv_target = ls_customer-CurrencyTarget
        iv_date   = ls_customer-ChangeRateDate ).

      " Bei Fehlern ist AMOUNT initial: keinen alten Zielbetrag anzeigen.
      " Die separate Validierung meldet den Grund und blockiert die Aktivierung.
      IF ls_customer-SalesVolumeTarget <> ls_conversion-amount
         OR ls_customer-ChangeRateDate <> ls_conversion-rate_date.
        APPEND VALUE #(
          %tky = ls_customer-%tky
          SalesVolumeTarget = ls_conversion-amount
          ChangeRateDate = ls_conversion-rate_date
        ) TO lt_updates.
      ENDIF.
    ENDLOOP.

    IF lt_updates IS NOT INITIAL.
      MODIFY ENTITIES OF zcs08r_customers IN LOCAL MODE
        ENTITY zcs08r_customers
          UPDATE FIELDS ( SalesVolumeTarget ChangeRateDate )
          WITH lt_updates
          REPORTED DATA(ls_update_messages).
      APPEND LINES OF ls_update_messages-zcs08r_customers TO rt_messages.
    ENDIF.
  ENDMETHOD.

  METHOD validateConversion.
    READ ENTITIES OF zcs08r_customers IN LOCAL MODE
      ENTITY zcs08r_customers
        FIELDS ( SalesVolume Currency CurrencyTarget ChangeRateDate SalesVolumeTarget )
        WITH CORRESPONDING #( keys )
        RESULT DATA(lt_customers).

    LOOP AT lt_customers INTO DATA(ls_customer).
      APPEND VALUE #(
        %tky = ls_customer-%tky
        %state_area = 'CONVERT_SALES'
      ) TO reported-zcs08r_customers.

      DATA(ls_conversion) = zcl_cs08_currency=>convert(
        iv_amount = ls_customer-SalesVolume
        iv_source = ls_customer-Currency
        iv_target = ls_customer-CurrencyTarget
        iv_date   = ls_customer-ChangeRateDate ).

      IF ls_conversion-ok = abap_true.
        IF ls_customer-SalesVolumeTarget = ls_conversion-amount
           AND ls_customer-ChangeRateDate = ls_conversion-rate_date.
          CONTINUE.
        ENDIF.
        ls_conversion-error_text = 'Die Umrechnung ist nicht aktuell. Bitte lassen Sie den Betrag erneut berechnen.'.
      ENDIF.

      APPEND VALUE #( %tky = ls_customer-%tky ) TO failed-zcs08r_customers.
      APPEND VALUE #(
        %tky = ls_customer-%tky
        %state_area = 'CONVERT_SALES'
        %element-CurrencyTarget = if_abap_behv=>mk-on
        %element-Currency = if_abap_behv=>mk-on
        %element-ChangeRateDate = if_abap_behv=>mk-on
        %msg = new_message_with_text(
          severity = if_abap_behv_message=>severity-error
          text = ls_conversion-error_text )
      ) TO reported-zcs08r_customers.
    ENDLOOP.
  ENDMETHOD.



  METHOD setCityOnModify.
    DATA(lt_messages) = completeCity(
      it_keys = CORRESPONDING #( keys )
      iv_report_unknown = abap_true ).
    reported-zcs08r_customers = CORRESPONDING #(
      BASE ( reported-zcs08r_customers )
      lt_messages ).
  ENDMETHOD.

  METHOD setCityOnSave.
    DATA(lt_messages) = completeCity(
      it_keys = CORRESPONDING #( keys )
      iv_report_unknown = abap_false ).
    reported-zcs08r_customers = CORRESPONDING #(
      BASE ( reported-zcs08r_customers )
      lt_messages ).
  ENDMETHOD.

  METHOD completeCity.
    READ ENTITIES OF zcs08r_customers IN LOCAL MODE
      ENTITY zcs08r_customers
        FIELDS ( Country Postcode City )
        WITH CORRESPONDING #( it_keys )
        RESULT DATA(lt_customers).

    DATA lt_updates TYPE TABLE FOR UPDATE zcs08r_customers.

    LOOP AT lt_customers INTO DATA(ls_customer).
      IF ls_customer-Postcode IS INITIAL.
        CONTINUE.
      ENDIF.

      DATA(lv_city) = zcl_cs08_postcode=>get_city(
        iv_country = ls_customer-Country
        iv_postcode = ls_customer-Postcode ).

      IF lv_city IS INITIAL.
        " Unbekannte Zuordnung: manuellen Ort nicht loeschen/erraten.
        IF iv_report_unknown = abap_true.
          APPEND VALUE #(
            %tky = ls_customer-%tky
            %element-Postcode = if_abap_behv=>mk-on
            %msg = new_message_with_text(
              severity = if_abap_behv_message=>severity-warning
              text = 'Für Land und Postleitzahl ist kein Ort hinterlegt. Bitte prüfen Sie den Ort.' )
          ) TO rt_messages.
        ENDIF.
        CONTINUE.
      ENDIF.

      " Nur wirkliche Aenderungen schreiben, damit die Ableitung konvergiert.
      IF ls_customer-City <> lv_city.
        APPEND VALUE #(
          %tky = ls_customer-%tky
          City = lv_city
        ) TO lt_updates.
      ENDIF.
    ENDLOOP.

    IF lt_updates IS NOT INITIAL.
      MODIFY ENTITIES OF zcs08r_customers IN LOCAL MODE
        ENTITY zcs08r_customers
          UPDATE FIELDS ( City )
          WITH lt_updates
          REPORTED DATA(ls_update_messages).
      APPEND LINES OF ls_update_messages-zcs08r_customers TO rt_messages.
    ENDIF.
  ENDMETHOD.


  METHOD validateEmail.
    READ ENTITIES OF zcs08r_customers IN LOCAL MODE
      ENTITY zcs08r_customers
        FIELDS ( Email )
        WITH CORRESPONDING #( keys )
        RESULT DATA(lt_customers).

    " Nur die vorhandene reine Pruefmethode verwenden, keinen Import starten.
    DATA(lo_import) = NEW zcl_cs08_import( ).

    LOOP AT lt_customers INTO DATA(ls_customer).
      " Bisherige Meldung dieses Pruefbereichs fuer die Instanz entfernen.
      " Ist die neue Eingabe gueltig/leer, wird keine neue Fehlermeldung gesetzt.
      APPEND VALUE #(
        %tky        = ls_customer-%tky
        %state_area = 'VALIDATE_EMAIL'
      ) TO reported-zcs08r_customers.

      " E-Mail ist optional. Ein eingegebener Wert muss jedoch gueltig sein.
      IF ls_customer-Email IS INITIAL.
        CONTINUE.
      ENDIF.

      IF lo_import->is_valid_email(
           iv_email = CONV string( ls_customer-Email ) ) = abap_false.

        APPEND VALUE #(
          %tky = ls_customer-%tky
        ) TO failed-zcs08r_customers.

        APPEND VALUE #(
          %tky           = ls_customer-%tky
          %state_area    = 'VALIDATE_EMAIL'
          %element-Email = if_abap_behv=>mk-on
          %msg           = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text     = 'Bitte geben Sie eine gültige E-Mail-Adresse ein, zum Beispiel name@firma.de.' )
        ) TO reported-zcs08r_customers.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.


  METHOD get_instance_authorizations.
    " Vorlaeufige Testfreigabe fuer die Fallstudie, noch keine fachliche
    " Berechtigungspruefung. Die PLZ-Zugriffskontrolle folgt bei T125.
    LOOP AT keys ASSIGNING FIELD-SYMBOL(<key>).
      APPEND INITIAL LINE TO result ASSIGNING FIELD-SYMBOL(<authorization>).
      <authorization>-%tky = <key>-%tky.

      IF requested_authorizations-%update = if_abap_behv=>mk-on.
        <authorization>-%update = if_abap_behv=>auth-allowed.
      ENDIF.

      IF requested_authorizations-%delete = if_abap_behv=>mk-on.
        <authorization>-%delete = if_abap_behv=>auth-allowed.
      ENDIF.

      IF requested_authorizations-%action-Edit = if_abap_behv=>mk-on.
        <authorization>-%action-Edit = if_abap_behv=>auth-allowed.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_global_authorizations.
    " Vorlaeufige Testfreigabe fuer CREATE im Trainingssystem.
    IF requested_authorizations-%create = if_abap_behv=>mk-on.
      result-%create = if_abap_behv=>auth-allowed.
    ENDIF.
  ENDMETHOD.



  METHOD cancelOrders.

    DATA lt_updates TYPE TABLE FOR UPDATE zcs08r_custorders.

    LOOP AT keys INTO DATA(ls_key).


      READ ENTITIES OF zcs08r_customers IN LOCAL MODE
        ENTITY zcs08r_customers BY \_Orders
          ALL FIELDS WITH VALUE #( ( %tky = ls_key-%tky ) )
          RESULT DATA(lt_orders)
          FAILED DATA(ls_read_failed).

      IF ls_read_failed IS NOT INITIAL.
        APPEND VALUE #( %tky = ls_key-%tky )
          TO failed-zcs08r_customers.
        APPEND VALUE #(
          %tky = ls_key-%tky
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text = 'Die Bestellungen konnten nicht gelesen werden.' )
        ) TO reported-zcs08r_customers.
        CONTINUE.
      ENDIF.

      CLEAR lt_updates.
      LOOP AT lt_orders INTO DATA(ls_order) WHERE Status <> 'BS'.
        APPEND VALUE #(
          %tky = ls_order-%tky
          Status = 'BS'
        ) TO lt_updates.
      ENDLOOP.

      IF lt_updates IS NOT INITIAL.
        MODIFY ENTITIES OF zcs08r_customers IN LOCAL MODE
          ENTITY zcs08r_custorders
            UPDATE FIELDS ( Status ) WITH lt_updates
            FAILED DATA(ls_update_failed)
            REPORTED DATA(ls_update_reported).

        reported-zcs08r_custorders = CORRESPONDING #(
          BASE ( reported-zcs08r_custorders )
          ls_update_reported-zcs08r_custorders ).

        IF ls_update_failed IS NOT INITIAL.
          APPEND VALUE #( %tky = ls_key-%tky )
            TO failed-zcs08r_customers.
          APPEND VALUE #(
            %tky = ls_key-%tky
            %msg = new_message_with_text(
              severity = if_abap_behv_message=>severity-error
              text = 'Die Stornierung konnte nicht vollständig ausgeführt werden.' )
          ) TO reported-zcs08r_customers.
          CONTINUE.
        ENDIF.
      ENDIF.

      READ ENTITIES OF zcs08r_customers IN LOCAL MODE
        ENTITY zcs08r_customers
          ALL FIELDS WITH VALUE #( ( %tky = ls_key-%tky ) )
          RESULT DATA(lt_customers).

      LOOP AT lt_customers INTO DATA(ls_customer).
        APPEND VALUE #(
          %tky = ls_customer-%tky
          %param = ls_customer
        ) TO result.
      ENDLOOP.

      DATA(lv_text) = |Auf Storniert gesetzt: { lines( lt_updates ) }.|.
      IF ls_key-%is_draft = if_abap_behv=>mk-on.
        lv_text = lv_text && ` Zum Übernehmen speichern.`.
      ENDIF.

      APPEND VALUE #(
        %tky = ls_key-%tky
        %msg = new_message_with_text(
          severity = if_abap_behv_message=>severity-success
          text = lv_text )
      ) TO reported-zcs08r_customers.

    ENDLOOP.

  ENDMETHOD.




  METHOD showStatistics.

    DATA lo_statistics TYPE REF TO zif_statistics08.

    TRY.
        lo_statistics = zcl_cs08_statistics_factory=>get_instance( ).
      CATCH zcx_cs08_statistics INTO DATA(lx_statistics).
        LOOP AT keys INTO DATA(ls_failed_key).
          APPEND VALUE #( %tky = ls_failed_key-%tky )
            TO failed-zcs08r_customers.
          APPEND VALUE #(
            %tky = ls_failed_key-%tky
            %op-%action-showStatistics = if_abap_behv=>mk-on
            %msg = new_message_with_text(
              severity = if_abap_behv_message=>severity-error
              text = lx_statistics->get_text( ) )
          ) TO reported-zcs08r_customers.
        ENDLOOP.
        RETURN.
    ENDTRY.

    LOOP AT keys INTO DATA(ls_key).

      IF ls_key-Customerid IS INITIAL.
        APPEND VALUE #( %tky = ls_key-%tky )
          TO failed-zcs08r_customers.
        APPEND VALUE #(
          %tky = ls_key-%tky
          %op-%action-showStatistics = if_abap_behv=>mk-on
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text = 'Bitte für die Statistik einen gespeicherten Kunden wählen.' )
        ) TO reported-zcs08r_customers.
        CONTINUE.
      ENDIF.

      IF ls_key-%param-FiscalYear < 1 OR ls_key-%param-FiscalYear > 9999
         OR ls_key-%param-Currency IS INITIAL
         OR ls_key-%param-KeyDate IS INITIAL.
        APPEND VALUE #( %tky = ls_key-%tky )
          TO failed-zcs08r_customers.
        APPEND VALUE #(
          %tky = ls_key-%tky
          %op-%action-showStatistics = if_abap_behv=>mk-on
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text = 'Bitte Geschäftsjahr (1–9999), Währung und Stichtag prüfen.' )
        ) TO reported-zcs08r_customers.
        CONTINUE.
      ENDIF.

      DATA(lv_average) = lo_statistics->averageSales(
        iv_customerid = ls_key-Customerid
        iv_year = ls_key-%param-FiscalYear
        iv_currency = ls_key-%param-Currency ).

      DATA(lv_maximum) = lo_statistics->maxSales(
        iv_customerid = ls_key-Customerid
        iv_currency = ls_key-%param-Currency ).

      DATA(lv_daily) = lo_statistics->daySales(
        iv_year = ls_key-%param-FiscalYear
        iv_currency = ls_key-%param-Currency
        iv_key_date = ls_key-%param-KeyDate ).

      DATA(lv_newline) = cl_abap_char_utilities=>newline.

      APPEND VALUE #(
        %tky = ls_key-%tky
        %op-%action-showStatistics = if_abap_behv=>mk-on
        %msg = new_message(
          id = 'ZCS08_STAT'
          number = '001'
          severity = if_abap_behv_message=>severity-information
          v1 = |Kunde { ls_key-Customerid } – GJ { ls_key-%param-FiscalYear } – { ls_key-%param-Currency }|
          v2 = |{ lv_newline }Durchschnitt: { lv_average DECIMALS = 2 }|
          v3 = |{ lv_newline }Max. Bestellbetrag: { lv_maximum DECIMALS = 2 }|
          v4 = |{ lv_newline }Pro Kalendertag (alle Kunden): { lv_daily DECIMALS = 2 }| )
      ) TO reported-zcs08r_customers.

    ENDLOOP.

  ENDMETHOD.


  " Die drei Methoden in IMPLEMENTATION des vorhandenen Kundenhandlers
  " einfuegen. Bestehende Methoden und Saver nicht ersetzen.

  METHOD updateSalesFromOrders.

    READ ENTITIES OF zcs08r_customers IN LOCAL MODE
      ENTITY zcs08r_customers
        FIELDS ( Currency CurrencyTarget ChangeRateDate
                 SalesVolume SalesVolumeTarget )
        WITH CORRESPONDING #( keys )
        RESULT DATA(lt_customers).

    DATA lt_updates TYPE TABLE FOR UPDATE zcs08r_customers.

    LOOP AT lt_customers INTO DATA(ls_customer).

      getOrderSalesTotal(
        EXPORTING is_customer = ls_customer
        IMPORTING ev_total = DATA(lv_total)
                  ev_error = DATA(lv_error) ).

      " Die anschliessende Validierung meldet diesen Fehler und blockiert.
      IF lv_error IS NOT INITIAL.
        CONTINUE.
      ENDIF.

      DATA(lv_sales) = CONV zcs08_customers-sales_volume( lv_total ).
      DATA(ls_conversion) = zcl_cs08_currency=>convert(
        iv_amount = lv_sales
        iv_source = ls_customer-Currency
        iv_target = ls_customer-CurrencyTarget
        iv_date   = ls_customer-ChangeRateDate ).

      " validateConversion ist bereits als always-Pruefung in Prepare aktiv.
      " Bei einem fehlenden Kurs liefert die Konvertierung Betrag 0 und die
      " bestehende Validierung verhindert die aktive Speicherung.
      IF ls_customer-SalesVolume = lv_sales
         AND ls_customer-SalesVolumeTarget = ls_conversion-amount
         AND ls_customer-ChangeRateDate = ls_conversion-rate_date.
        CONTINUE.
      ENDIF.

      APPEND VALUE #(
        %tky = ls_customer-%tky
        SalesVolume       = lv_sales
        SalesVolumeTarget = ls_conversion-amount
        ChangeRateDate    = ls_conversion-rate_date
      ) TO lt_updates.

    ENDLOOP.

    IF lt_updates IS NOT INITIAL.
      MODIFY ENTITIES OF zcs08r_customers IN LOCAL MODE
        ENTITY zcs08r_customers
          UPDATE FIELDS ( SalesVolume SalesVolumeTarget ChangeRateDate )
          WITH lt_updates
          REPORTED DATA(ls_update_reported).

      reported-zcs08r_customers = CORRESPONDING #(
        BASE ( reported-zcs08r_customers )
        ls_update_reported-zcs08r_customers ).
    ENDIF.

  ENDMETHOD.

  METHOD validateOrderSales.

    READ ENTITIES OF zcs08r_customers IN LOCAL MODE
      ENTITY zcs08r_customers
        FIELDS ( Currency )
        WITH CORRESPONDING #( keys )
        RESULT DATA(lt_customers).

    LOOP AT lt_customers INTO DATA(ls_customer).

      APPEND VALUE #(
        %tky = ls_customer-%tky
        %state_area = 'ORDER_SALES'
      ) TO reported-zcs08r_customers.

      getOrderSalesTotal(
        EXPORTING is_customer = ls_customer
        IMPORTING ev_total = DATA(lv_total)
                  ev_error = DATA(lv_error) ).

      IF lv_error IS NOT INITIAL.
        APPEND VALUE #( %tky = ls_customer-%tky )
          TO failed-zcs08r_customers.

        APPEND VALUE #(
          %tky = ls_customer-%tky
          %state_area = 'ORDER_SALES'
          %element-Currency = if_abap_behv=>mk-on
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text = lv_error )
        ) TO reported-zcs08r_customers.
      ENDIF.

    ENDLOOP.

  ENDMETHOD.

  METHOD getOrderSalesTotal.

    CLEAR ev_total.
    CLEAR ev_error.

    " EML liest den aktuellen Entwurf einschliesslich ungespeicherter
    " neuer/geaenderter Bestellungen und beruecksichtigt Loeschungen.
    READ ENTITIES OF zcs08r_customers IN LOCAL MODE
      ENTITY zcs08r_customers BY \_Orders
        FIELDS ( OrderTotal Currency )
        WITH VALUE #( ( %tky = is_customer-%tky ) )
        RESULT DATA(lt_orders)
        FAILED DATA(ls_read_failed).

    IF ls_read_failed IS NOT INITIAL.
      ev_error = 'Bestellungen konnten nicht gelesen werden.'.
      RETURN.
    ENDIF.

    IF lt_orders IS NOT INITIAL AND is_customer-Currency IS INITIAL.
      ev_error = 'Bitte die Kundenwährung auswählen.'.
      RETURN.
    ENDIF.

    LOOP AT lt_orders INTO DATA(ls_order).
      IF ls_order-Currency IS INITIAL
         OR ls_order-Currency <> is_customer-Currency.
        ev_error = 'Bitte Kunden- und Bestellwährung angleichen.'.
        RETURN.
      ENDIF.
      ev_total = ev_total + CONV decfloat34( ls_order-OrderTotal ).
    ENDLOOP.

    " SalesVolume ist aktuell CURR(10,2). Explizite DB-Feldgrenze;
    " ein ABAP-Packed-Feld koennte technisch eine weitere Ziffer halten.
    IF abs( ev_total ) > CONV decfloat34( '99999999.99' ).
      ev_error = 'Umsatz überschreitet die Feldgröße.'.
    ENDIF.

  ENDMETHOD.


ENDCLASS.


CLASS lsc_zcs08r_customers DEFINITION
  INHERITING FROM cl_abap_behavior_saver.

  PROTECTED SECTION.
    METHODS adjust_numbers REDEFINITION.
    METHODS cleanup_finalize REDEFINITION.
ENDCLASS.

CLASS lsc_zcs08r_customers IMPLEMENTATION.

  METHOD adjust_numbers.
    TRY.
        " Neue Kontakte zu neuen Kunden haben noch keine Customerid.
        " Der RAP-Puffer kennt den Elternbezug bereits ueber die %pid.
        IF mapped-zcs08r_contacts IS NOT INITIAL.
          READ ENTITIES OF zcs08r_customers IN LOCAL MODE
            ENTITY zcs08r_contacts BY \_Customer
              FROM VALUE #(
                FOR contact IN mapped-zcs08r_contacts
                WHERE ( %tmp-Customerid IS INITIAL )
                ( %pid = contact-%pid
                  %key = contact-%tmp ) )
              LINK DATA(lt_contact_customer_links)
              FAILED DATA(ls_parent_read_failed).

          IF ls_parent_read_failed IS NOT INITIAL.
            RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: Elternbezug eines neuen Kontakts konnte nicht gelesen werden' ).
          ENDIF.
        ENDIF.

        " Neue Bestellungen zu neuen Kunden: vorlaeufigen Elternbezug lesen.
        IF mapped-zcs08r_custorders IS NOT INITIAL.
          READ ENTITIES OF zcs08r_customers IN LOCAL MODE
            ENTITY zcs08r_custorders BY \_Customer
              FROM VALUE #(
                FOR customer_order IN mapped-zcs08r_custorders
                WHERE ( %tmp-Customerid IS INITIAL )
                ( %pid = customer_order-%pid
                  %key = customer_order-%tmp ) )
              LINK DATA(lt_order_customer_links)
              FAILED DATA(ls_order_parent_read_failed).

          IF ls_order_parent_read_failed IS NOT INITIAL.
            RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: Elternbezug einer neuen Bestellung konnte nicht gelesen werden' ).
          ENDIF.
        ENDIF.

        " Neue Positionen zu neuen Bestellungen: direkten Elternbezug lesen.
        " Entscheidend ist _Order, nicht nur der Bezug zum Kunden.
        IF mapped-zcs08r_orderitems IS NOT INITIAL.
          READ ENTITIES OF zcs08r_customers IN LOCAL MODE
            ENTITY zcs08r_orderitems BY \_Order
              FROM VALUE #(
                FOR order_item IN mapped-zcs08r_orderitems
                WHERE ( %tmp-Customerid IS INITIAL OR %tmp-Orderid IS INITIAL )
                ( %pid = order_item-%pid
                  %key = order_item-%tmp ) )
              LINK DATA(lt_item_order_links)
              FAILED DATA(ls_item_parent_read_failed).

          IF ls_item_parent_read_failed IS NOT INITIAL.
            RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: Elternbestellung einer neuen Position konnte nicht gelesen werden' ).
          ENDIF.
        ENDIF.

        " 1. Neue Kunden erhalten ihre bisherige Nummernkreis-Nummer.
        LOOP AT mapped-zcs08r_customers
             ASSIGNING FIELD-SYMBOL(<customer_mapping>).
          <customer_mapping>-%key-Customerid =
            zcl_cs08_numbering=>next_customer_id( ).
        ENDLOOP.

        " 2. Jeden neuen Kontakt dem endgueltigen Kunden zuordnen.
        LOOP AT mapped-zcs08r_contacts
             ASSIGNING FIELD-SYMBOL(<contact_mapping>).

          IF <contact_mapping>-%tmp-Customerid IS NOT INITIAL.
            " Neuer Kontakt zu einem bereits vorhandenen Kunden.
            <contact_mapping>-%key-Customerid =
              <contact_mapping>-%tmp-Customerid.
          ELSE.
            " Neuer Kunde und neuer Kontakt werden gemeinsam aktiviert.
            READ TABLE lt_contact_customer_links
              ASSIGNING FIELD-SYMBOL(<parent_link>)
              WITH KEY pid COMPONENTS source-%pid = <contact_mapping>-%pid.

            IF sy-subrc <> 0.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: RAP-Elternzuordnung fuer neuen Kontakt fehlt' ).
            ENDIF.

            READ TABLE mapped-zcs08r_customers
              ASSIGNING FIELD-SYMBOL(<parent_mapping>)
              WITH KEY pid COMPONENTS %pid = <parent_link>-target-%pid.

            IF sy-subrc <> 0.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: Kundennummer im Eltern-Mapping fehlt' ).
            ENDIF.

            IF <parent_mapping>-%key-Customerid IS INITIAL.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: endgueltige Kundennummer ist leer' ).
            ENDIF.

            <contact_mapping>-%key-Customerid =
              <parent_mapping>-%key-Customerid.
          ENDIF.
        ENDLOOP.

        " 3. Kontakt-IDs je Kunde ab der hoechsten vorhandenen ID vergeben.
        " RAP sperrt den Kunden als Lock-Master fuer UI-Aenderungen.
        LOOP AT mapped-zcs08r_contacts INTO DATA(ls_contact_group)
             GROUP BY ls_contact_group-Customerid.

          SELECT SINGLE FROM zcs08_contacts
            FIELDS MAX( contactid )
            WHERE customerid = @ls_contact_group-Customerid
            INTO @DATA(lv_highest_contactid).

          DATA(lv_next_contact_number) = CONV i( lv_highest_contactid ).
          DATA lv_contactid TYPE n LENGTH 6.

          LOOP AT GROUP ls_contact_group
               ASSIGNING FIELD-SYMBOL(<numbered_contact>).
            IF lv_next_contact_number >= 999999.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = |Kontakt-ID-Bereich fuer Kunde { ls_contact_group-Customerid } ist ausgeschoepft| ).
            ENDIF.

            lv_next_contact_number += 1.
            lv_contactid = lv_next_contact_number.
            <numbered_contact>-%key-Contactid = lv_contactid.
          ENDLOOP.
        ENDLOOP.

        " 4. Neue Bestellungen dem endgueltigen Kunden zuordnen.
        LOOP AT mapped-zcs08r_custorders
             ASSIGNING FIELD-SYMBOL(<order_mapping>).

          IF <order_mapping>-%tmp-Customerid IS NOT INITIAL.
            <order_mapping>-%key-Customerid =
              <order_mapping>-%tmp-Customerid.
          ELSE.
            READ TABLE lt_order_customer_links
              ASSIGNING FIELD-SYMBOL(<order_parent_link>)
              WITH KEY pid COMPONENTS source-%pid = <order_mapping>-%pid.

            IF sy-subrc <> 0.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: RAP-Elternzuordnung fuer neue Bestellung fehlt' ).
            ENDIF.

            READ TABLE mapped-zcs08r_customers
              ASSIGNING FIELD-SYMBOL(<order_customer_mapping>)
              WITH KEY pid COMPONENTS %pid = <order_parent_link>-target-%pid.

            IF sy-subrc <> 0.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: Kundennummer im Bestell-Eltern-Mapping fehlt' ).
            ENDIF.

            IF <order_customer_mapping>-%key-Customerid IS INITIAL.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: endgueltige Kundennummer der Bestellung ist leer' ).
            ENDIF.

            <order_mapping>-%key-Customerid =
              <order_customer_mapping>-%key-Customerid.
          ENDIF.
        ENDLOOP.

        " 5. Sechsstellige Bestellnummern je Kunde vergeben.
        " Customerid + Orderid bilden zusammen den fachlichen Schluessel.
        LOOP AT mapped-zcs08r_custorders INTO DATA(ls_order_group)
             GROUP BY ls_order_group-Customerid.

          SELECT SINGLE FROM zcs08_custorders
            FIELDS MAX( orderid )
            WHERE customerid = @ls_order_group-Customerid
            INTO @DATA(lv_highest_orderid).

          " Vorhandene Bestellnummern muessen zur numerischen Regel passen.
          IF lv_highest_orderid IS NOT INITIAL
             AND lv_highest_orderid CN '0123456789'.
            RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = |Bestellnummer { lv_highest_orderid } bei Kunde { ls_order_group-Customerid } ist nicht sechsstellig numerisch| ).
          ENDIF.

          DATA(lv_next_order_number) = COND i(
            WHEN lv_highest_orderid IS INITIAL THEN 0
            ELSE CONV i( lv_highest_orderid ) ).
          DATA lv_orderid TYPE n LENGTH 6.

          LOOP AT GROUP ls_order_group
               ASSIGNING FIELD-SYMBOL(<numbered_order>).
            IF lv_next_order_number >= 999999.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = |Bestellnummern fuer Kunde { ls_order_group-Customerid } sind ausgeschoepft| ).
            ENDIF.

            lv_next_order_number += 1.
            lv_orderid = lv_next_order_number.
            <numbered_order>-%key-Orderid = lv_orderid.
          ENDLOOP.
        ENDLOOP.

        " 6. Neue Positionen der endgueltigen Bestellung zuordnen.
        LOOP AT mapped-zcs08r_orderitems
             ASSIGNING FIELD-SYMBOL(<item_mapping>).

          IF <item_mapping>-%tmp-Customerid IS NOT INITIAL
             AND <item_mapping>-%tmp-Orderid IS NOT INITIAL.
            " Neue Position zu einer bereits vorhandenen Bestellung.
            <item_mapping>-%key-Customerid = <item_mapping>-%tmp-Customerid.
            <item_mapping>-%key-Orderid = <item_mapping>-%tmp-Orderid.
          ELSE.
            " Die Elternbestellung ist ebenfalls neu. Deren finales Mapping
            " enthaelt jetzt sowohl Customerid als auch Orderid.
            READ TABLE lt_item_order_links
              ASSIGNING FIELD-SYMBOL(<item_parent_link>)
              WITH KEY pid COMPONENTS source-%pid = <item_mapping>-%pid.

            IF sy-subrc <> 0.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: RAP-Elternzuordnung fuer neue Position fehlt' ).
            ENDIF.

            READ TABLE mapped-zcs08r_custorders
              ASSIGNING FIELD-SYMBOL(<item_parent_mapping>)
              WITH KEY pid COMPONENTS %pid = <item_parent_link>-target-%pid.

            IF sy-subrc <> 0.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: Schluessel im Bestell-Mapping der Position fehlt' ).
            ENDIF.

            IF <item_parent_mapping>-%key-Customerid IS INITIAL
               OR <item_parent_mapping>-%key-Orderid IS INITIAL.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = 'Interner Fehler: endgueltiger Elternschluessel der Position ist unvollstaendig' ).
            ENDIF.

            <item_mapping>-%key-Customerid =
              <item_parent_mapping>-%key-Customerid.
            <item_mapping>-%key-Orderid =
              <item_parent_mapping>-%key-Orderid.
          ENDIF.
        ENDLOOP.

        " 7. Positionen je vollstaendigem Bestellschluessel nummerieren.
        " Gleiche Orderid bei unterschiedlichen Kunden ist zulaessig.
        LOOP AT mapped-zcs08r_orderitems INTO DATA(ls_item_group)
             GROUP BY ( Customerid = ls_item_group-Customerid
                        Orderid    = ls_item_group-Orderid )
             INTO DATA(ls_item_order_key).

          SELECT SINGLE FROM zcs08_orderitems
            FIELDS MAX( orderitem )
            WHERE customerid = @ls_item_order_key-Customerid
              AND orderid = @ls_item_order_key-Orderid
            INTO @DATA(lv_highest_orderitem).

          IF lv_highest_orderitem IS NOT INITIAL
             AND lv_highest_orderitem CN '0123456789'.
            RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = |Positionsnummer { lv_highest_orderitem } ist nicht dreistellig numerisch| ).
          ENDIF.

          DATA(lv_next_item_number) = COND i(
            WHEN lv_highest_orderitem IS INITIAL THEN 0
            ELSE CONV i( lv_highest_orderitem ) ).
          DATA lv_orderitem TYPE n LENGTH 3.

          LOOP AT GROUP ls_item_order_key
               ASSIGNING FIELD-SYMBOL(<numbered_item>).
            IF lv_next_item_number >= 999.
              RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text = |Positionsnummern fuer Kunde { ls_item_order_key-Customerid }, Bestellung { ls_item_order_key-Orderid } sind ausgeschoepft| ).
            ENDIF.

            lv_next_item_number += 1.
            lv_orderitem = lv_next_item_number.
            <numbered_item>-%key-Orderitem = lv_orderitem.
          ENDLOOP.
        ENDLOOP.

      CATCH zcx_cs08_import INTO DATA(lx_numbering).
        " Technischer Notabbruch nach dem Point-of-no-return.
        RAISE EXCEPTION NEW lcx_cs08_rap_numbering( iv_text  = lx_numbering->error_text
                                                    previous = lx_numbering ).
    ENDTRY.

    " %pre/%pid/%tmp bleiben erhalten; nur %key wird gesetzt.
    " Alle vier Entitaeten haben jetzt eine explizite Schluesselzuordnung.
    " Die Speicherung und den Commit uebernimmt das Managed RAP Framework.
  ENDMETHOD.

  METHOD cleanup_finalize.
    " Kein eigener statischer Puffer vorhanden, daher nichts zu bereinigen.
  ENDMETHOD.

ENDCLASS.

