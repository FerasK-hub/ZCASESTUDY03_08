CLASS zcl_cs08_pc_country_init DEFINITION
  PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_cs08_pc_country_init IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    " Einmalige Ergaenzung der vom Anwender als deutsch bestaetigten Liste.
    " Keine automatische Laendererkennung anhand der PLZ!
    CONSTANTS lc_country TYPE zcs08_postcodes-country VALUE 'DE'.
    DATA lt_insert TYPE STANDARD TABLE OF zcs08_postcodes WITH EMPTY KEY.
    DATA lv_existing TYPE i.
    DATA lv_conflicts TYPE i.
    DATA lv_invalid TYPE i.
    DATA lv_inserted TYPE i.
    DATA lv_empty_country TYPE zcs08_postcodes-country.

    TRY.
        SELECT FROM zcs08_postcodes
          FIELDS country, postcode, city
          WHERE country = @lv_empty_country
          INTO TABLE @DATA(lt_source).

        SELECT FROM zcs08_postcodes
          FIELDS country, postcode, city
          WHERE country = @lc_country
          INTO TABLE @DATA(lt_target).

        LOOP AT lt_source INTO DATA(ls_source).
          IF ls_source-postcode IS INITIAL OR ls_source-city IS INITIAL.
            lv_invalid += 1.
            CONTINUE.
          ENDIF.

          READ TABLE lt_target INTO DATA(ls_target)
            WITH KEY postcode = ls_source-postcode.
          IF sy-subrc = 0.
            DATA(lv_source_city) = to_upper( CONV string( ls_source-city ) ).
            DATA(lv_target_city) = to_upper( CONV string( ls_target-city ) ).
            CONDENSE lv_source_city.
            CONDENSE lv_target_city.
            IF lv_source_city = lv_target_city.
              lv_existing += 1.
            ELSE.
              lv_conflicts += 1.
              out->write( |Konflikt bei DE/{ ls_source-postcode }: | &&
                          |Bestand '{ ls_target-city }', Quelle '{ ls_source-city }'.| ).
            ENDIF.
            CONTINUE.
          ENDIF.

          APPEND VALUE #(
            country = lc_country
            postcode = ls_source-postcode
            city = ls_source-city
          ) TO lt_insert.
        ENDLOOP.

        " Bei widerspruechlichen Orten keine Teilumstellung ausfuehren.
        IF lv_conflicts > 0.
          out->write( |Abbruch: { lv_conflicts } Ortskonflikte. Keine Daten geändert.| ).
          RETURN.
        ENDIF.

        IF lt_insert IS NOT INITIAL.
          INSERT zcs08_postcodes FROM TABLE @lt_insert ACCEPTING DUPLICATE KEYS.
          lv_inserted = sy-dbcnt.
          COMMIT WORK.
        ENDIF.

        out->write( |DE-Zuordnungen ergänzt: { lv_inserted }| ).
        out->write( |Bereits vorhanden: { lv_existing }| ).
        out->write( |Leere PLZ/Orte ausgelassen: { lv_invalid }| ).
        out->write( 'Alte Zuordnungen mit leerem Land bleiben erhalten.' ).
        out->write( 'Kunden, Kontakte und Nummernkreise wurden nicht geändert.' ).

      CATCH cx_root INTO DATA(lx_error).
        ROLLBACK WORK.
        out->write( |Ergänzung fehlgeschlagen: { lx_error->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

