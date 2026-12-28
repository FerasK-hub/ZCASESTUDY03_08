CLASS zcl_ewm_prepare_fiori_demo DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_ewm_prepare_fiori_demo IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    TRY.
        DATA(demo) = zcl_ewm_demo_10_8_2=>create_fixture( out = out ).
      CATCH cx_uuid_error cx_sy_open_sql_db INTO DATA(seed_error).
        out->write( |FEHLER beim Anlegen der Demodaten – { seed_error->get_text( ) }| ).
        RETURN.
    ENDTRY.

    out->write( 'Fiori-Demo bereit. Aufgabe 1 ist offen und für 10 ST reserviert.' ).
    out->write( |Artikel { demo-product }| ).
    out->write( |Lager { demo-warehouse }, Quellplatz { demo-source_bin }| ).
    out->write( |Alternativplatz { demo-alt_bin } mit 2 ST freiem Bestand| ).
  ENDMETHOD.
ENDCLASS.

