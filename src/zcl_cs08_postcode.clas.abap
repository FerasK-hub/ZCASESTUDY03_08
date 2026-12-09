CLASS zcl_cs08_postcode DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

    CLASS-METHODS get_city
      IMPORTING
                VALUE(iv_country)  TYPE zcs08_postcodes-country
                VALUE(iv_postcode) TYPE zcs08_postcodes-postcode
      RETURNING VALUE(rv_city)     TYPE zcs08_postcodes-city.

  PRIVATE SECTION.
    CLASS-METHODS normalize_key
      IMPORTING
        iv_country  TYPE zcs08_postcodes-country
        iv_postcode TYPE zcs08_postcodes-postcode
      EXPORTING
        ev_country  TYPE zcs08_postcodes-country
        ev_postcode TYPE zcs08_postcodes-postcode.
ENDCLASS.


CLASS zcl_cs08_postcode IMPLEMENTATION.

  METHOD normalize_key.
    ev_country = to_upper( iv_country ).
    ev_postcode = to_upper( iv_postcode ).
    CONDENSE ev_country NO-GAPS.
    CONDENSE ev_postcode NO-GAPS.
  ENDMETHOD.

  METHOD get_city.
    normalize_key(
      EXPORTING iv_country = iv_country iv_postcode = iv_postcode
      IMPORTING ev_country = DATA(lv_country)
                ev_postcode = DATA(lv_postcode) ).

    IF lv_postcode IS INITIAL.
      RETURN.
    ENDIF.

    " Nur exakte Zuordnung nach normalisiertem Land UND normalisierter PLZ.
    SELECT SINGLE FROM zcs08_postcodes
      FIELDS city
      WHERE country = @lv_country AND postcode = @lv_postcode
      INTO @rv_city.
  ENDMETHOD.

  METHOD if_oo_adt_classrun~main.
    " F9 ist eine eigenstaendige Einrichtung. Die App ruft nur GET_CITY auf.
    " Referenzdaten aus dem vorhandenen Kundenbestand, keine externen Daten.
    TYPES:
      BEGIN OF ty_candidate,
        country      TYPE zcs08_postcodes-country,
        postcode     TYPE zcs08_postcodes-postcode,
        city         TYPE zcs08_postcodes-city,
        city_compare TYPE string,
        ambiguous    TYPE abap_bool,
      END OF ty_candidate.

    DATA lt_candidates TYPE HASHED TABLE OF ty_candidate
      WITH UNIQUE KEY country postcode.
    DATA lt_existing TYPE HASHED TABLE OF zcs08_postcodes
      WITH UNIQUE KEY country postcode.
    DATA lt_insert TYPE STANDARD TABLE OF zcs08_postcodes WITH EMPTY KEY.
    DATA lv_ambiguous TYPE i.
    DATA lv_kept TYPE i.
    DATA lv_inserted TYPE i.

    TRY.
        SELECT FROM zcs08_customers
          FIELDS country, postcode, city
          INTO TABLE @DATA(lt_source).

        LOOP AT lt_source INTO DATA(ls_source).
          normalize_key(
            EXPORTING iv_country = ls_source-country iv_postcode = ls_source-postcode
            IMPORTING ev_country = DATA(lv_country)
                      ev_postcode = DATA(lv_postcode) ).
          DATA(lv_city) = ls_source-city.
          CONDENSE lv_city.

          IF lv_postcode IS INITIAL OR lv_city IS INITIAL.
            CONTINUE.
          ENDIF.

          DATA(lv_city_compare) = to_upper( CONV string( lv_city ) ).
          READ TABLE lt_candidates ASSIGNING FIELD-SYMBOL(<candidate>)
            WITH TABLE KEY country = lv_country postcode = lv_postcode.

          IF sy-subrc <> 0.
            INSERT VALUE #(
              country = lv_country postcode = lv_postcode city = lv_city
              city_compare = lv_city_compare
            ) INTO TABLE lt_candidates.
          ELSEIF <candidate>-city_compare <> lv_city_compare.
            " Unterschiedliche Orte fuer denselben Schluessel nicht erraten.
            <candidate>-ambiguous = abap_true.
          ENDIF.
        ENDLOOP.

        SELECT FROM zcs08_postcodes
          FIELDS *
          INTO TABLE @lt_existing.

        LOOP AT lt_candidates ASSIGNING <candidate>.
          IF <candidate>-ambiguous = abap_true.
            lv_ambiguous += 1.
            CONTINUE.
          ENDIF.

          READ TABLE lt_existing TRANSPORTING NO FIELDS
            WITH TABLE KEY country = <candidate>-country
                           postcode = <candidate>-postcode.
          IF sy-subrc = 0.
            lv_kept += 1.
            CONTINUE.
          ENDIF.

          APPEND VALUE #(
            country = <candidate>-country
            postcode = <candidate>-postcode
            city = <candidate>-city
          ) TO lt_insert.
        ENDLOOP.

        IF lt_insert IS NOT INITIAL.
          INSERT zcs08_postcodes FROM TABLE @lt_insert ACCEPTING DUPLICATE KEYS.
          lv_inserted = sy-dbcnt.
        ENDIF.
        COMMIT WORK.

        out->write( |Kunden gelesen: { lines( lt_source ) }| ).
        out->write( |Neue Ortszuordnungen: { lv_inserted }| ).
        out->write( |Vorhandene Zuordnungen beibehalten: { lv_kept }| ).
        out->write( |Mehrdeutige Zuordnungen ausgelassen: { lv_ambiguous }| ).
        out->write( 'Ein leeres Land bleibt leer; es wird kein Land angenommen.' ).

        SELECT FROM zcs08_postcodes
          FIELDS country, postcode, city
          ORDER BY country, postcode
          INTO TABLE @DATA(lt_examples)
          UP TO 10 ROWS.
        out->write( data = lt_examples name = 'Beispielzuordnungen' ).

      CATCH cx_root INTO DATA(lx_error).
        ROLLBACK WORK.
        out->write( |Einrichtung fehlgeschlagen: { lx_error->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

