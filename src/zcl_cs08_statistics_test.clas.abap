CLASS zcl_cs08_statistics_test DEFINITION
  PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

ENDCLASS.

CLASS zcl_cs08_statistics_test IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.

    DATA(lv_today) = cl_abap_context_info=>get_system_date( ).

    " Einen nutzbaren Testfall aus vorhandenen Bestellungen waehlen.
    SELECT FROM zcs08_custorders
      FIELDS customerid, orderid, order_date, currency
      WHERE order_date >= '00010101'
        AND order_date <= @lv_today
        AND currency <> ' '
      ORDER BY order_date DESCENDING, customerid, orderid
      INTO TABLE @DATA(lt_example)
      UP TO 1 ROWS.

    IF lt_example IS INITIAL.
      out->write( 'Kein Testfall gefunden: Bitte eine Bestellung mit Datum bis heute und Währung speichern.' ).
      RETURN.
    ENDIF.

    DATA(ls_example) = lt_example[ 1 ].
    DATA(lv_year) = CONV i( ls_example-order_date(4) ).

    " Die Referenz verwendet den Vertrag, nicht den konkreten Klassentyp.
    DATA lo_statistics TYPE REF TO zif_statistics08.

    TRY.
        lo_statistics =
          zcl_cs08_statistics_factory=>get_instance( ).

      CATCH zcx_cs08_statistics INTO DATA(lx_statistics).
        out->write( lx_statistics->get_text( ) ).
        RETURN.
    ENDTRY.

    DATA(lv_average) = lo_statistics->averageSales(
      iv_customerid = ls_example-customerid
      iv_year       = lv_year
      iv_currency   = ls_example-currency ).

    DATA(lv_maximum) = lo_statistics->maxSales(
      iv_customerid = ls_example-customerid
      iv_currency   = ls_example-currency ).

    DATA(lv_daily_average) = lo_statistics->daySales(
      iv_year       = lv_year
      iv_currency   = ls_example-currency
      iv_key_date   = lv_today ).

    out->write( 'STATISTIK-TEST MIT VORHANDENEN DATEN' ).
    out->write( |Kunde: { ls_example-customerid }| ).
    out->write( |Geschäftsjahr: { lv_year }| ).
    out->write( |Währung: { ls_example-currency }| ).
    out->write( |Stichtag: { lv_today DATE = USER }| ).
    out->write( |AverageSales: { lv_average DECIMALS = 2 } { ls_example-currency }| ).
    out->write( |MaxSales: { lv_maximum DECIMALS = 2 } { ls_example-currency }| ).
    out->write( |DaySales: { lv_daily_average DECIMALS = 2 } { ls_example-currency }| ).

    out->write( 'AverageSales: Kunde und ganzes Geschäftsjahr.' ).
    out->write( 'MaxSales: Kunde über alle Jahre.' ).
    out->write( 'DaySales: alle Kunden bis zum Stichtag; bei vergangenen Jahren bis zum Jahresende.' ).

    SELECT FROM zcs08_custorders
      FIELDS orderid, order_date, order_total, status
      WHERE customerid = @ls_example-customerid
        AND currency = @ls_example-currency
      ORDER BY order_date, orderid
      INTO TABLE @DATA(lt_customer_orders).

    out->write( data = lt_customer_orders
                name = 'Bestellungen des Testkunden zum Vergleichen' ).
    out->write( 'Nur Lesezugriffe; keine Datenänderung und keine Nummernvergabe.' ).

  ENDMETHOD.

ENDCLASS.

