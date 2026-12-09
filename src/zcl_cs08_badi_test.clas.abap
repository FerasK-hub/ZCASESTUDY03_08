CLASS zcl_cs08_badi_test DEFINITION
  PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.


CLASS zcl_cs08_badi_test IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    " Fictitious inputs only. No import, SQL writes or number-range calls.
    DATA lo_badi TYPE REF TO zbadi_cs08_import_info.
    DATA lt_ids TYPE zif_cs08_import_info=>tt_customer_ids.
    DATA lt_issues TYPE zif_cs08_import_info=>tt_issues.
    DATA ls_info TYPE zif_cs08_import_info=>ty_info.
    lt_ids = VALUE #( ( '900001' ) ( '900002' ) ).
    lt_issues = VALUE #( ( source_row = 19 severity = 'W' )
                        ( source_row = 180 severity = 'E' )
                        ( source_row = 212 severity = 'E' ) ).

    TRY.
        GET BADI lo_badi.
        CALL BADI lo_badi->get_info
          EXPORTING
            it_new_customer_ids = lt_ids
            iv_new_contacts     = 1
            it_issues           = lt_issues
          IMPORTING
            es_info             = ls_info.

        out->write( |BAdI-Anbieter: { ls_info-provider }| ).
        out->write( |Neue Kunden (Testdaten): { ls_info-new_customers }| ).
        out->write( |Neue Zusatzkontakte (Testdaten): { ls_info-new_contacts }| ).
        out->write( |Fehlermeldungen: { ls_info-error_count }| ).
        out->write( |Warnungen: { ls_info-warning_count }| ).
        out->write( data = ls_info-new_customer_ids name = 'Neue Kunden-IDs (Testdaten)' ).
        out->write( data = ls_info-error_source_rows name = 'Fehlerhafte Quellzeilen' ).
        out->write( 'Nur Testdaten verarbeitet; keine Datenbankaenderung, keine Nummer gezogen.' ).
      CATCH cx_root INTO DATA(lx_error).
        out->write( |BAdI-Test fehlgeschlagen: { lx_error->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

