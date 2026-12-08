CLASS zcl_cs08_nr_setup DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

ENDCLASS.


CLASS zcl_cs08_nr_setup IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    TRY.
        zcl_cs08_numbering=>ensure_interval( ).
        COMMIT WORK.

        cl_numberrange_intervals=>read(
          EXPORTING object = zcl_cs08_numbering=>number_range_object
          IMPORTING interval = DATA(lt_intervals) ).

        out->write( 'Nummernkreis ZCS08_CUST, Intervall 01 ist eingerichtet.' ).
        out->write( 'Bereich: 000001 bis 999999. Bestehender Zaehlerstand bleibt erhalten.' ).
        out->write( 'Dieser Einrichtungslauf zieht keine Kundennummer.' ).
        out->write( lt_intervals ).
      CATCH zcx_cs08_import INTO DATA(lx_setup).
        ROLLBACK WORK.
        out->write( lx_setup->error_text ).
      CATCH cx_root INTO DATA(lx_error).
        ROLLBACK WORK.
        out->write( lx_error->get_text( ) ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

