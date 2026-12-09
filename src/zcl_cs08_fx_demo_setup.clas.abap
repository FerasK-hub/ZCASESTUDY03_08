CLASS zcl_cs08_fx_demo_setup DEFINITION
  PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_cs08_fx_demo_setup IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    " Bewusst fiktive Kurse fuer reproduzierbare Schulungsbeispiele.
    " Keine Marktkurse und kein Ersatz fuer produktive Wechselkursdaten.
    CONSTANTS lc_valid_from TYPE d VALUE '20261209'.
    DATA lt_seed TYPE STANDARD TABLE OF zcs08_exchrates WITH EMPTY KEY.

    lt_seed = VALUE #(
      ( source_currency = 'EUR' target_currency = 'USD'
        valid_from = lc_valid_from rate = '1.10000000' )
      ( source_currency = 'EUR' target_currency = 'GBP'
        valid_from = lc_valid_from rate = '0.85000000' )
      ( source_currency = 'EUR' target_currency = 'CHF'
        valid_from = lc_valid_from rate = '0.95000000' )
    ).

    TRY.
        " Vorhandene Schluessel werden weder ueberschrieben noch geloescht.
        INSERT zcs08_exchrates FROM TABLE @lt_seed ACCEPTING DUPLICATE KEYS.
        DATA(lv_added) = sy-dbcnt.
        COMMIT WORK.

        out->write( 'FIKTIVE Übungskurse: 1 Einheit Quelle entspricht RATE Einheiten Ziel.' ).
        out->write( |Neue Übungskurse: { lv_added }| ).
        out->write( 'Vorhandene Kurse beibehalten; Kunden und Nummernkreise nicht geändert.' ).

        SELECT FROM zcs08_exchrates
          FIELDS source_currency, target_currency, valid_from, rate
          WHERE source_currency = 'EUR'
            AND valid_from = @lc_valid_from
          ORDER BY target_currency
          INTO TABLE @DATA(lt_actual).
        out->write( data = lt_actual name = 'Gespeicherte Übungskurse' ).

      CATCH cx_root INTO DATA(lx_error).
        ROLLBACK WORK.
        out->write( |Einrichtung fehlgeschlagen: { lx_error->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

