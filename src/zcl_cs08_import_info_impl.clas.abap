CLASS zcl_cs08_import_info_impl DEFINITION
  PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_cs08_import_info.
ENDCLASS.

CLASS zcl_cs08_import_info_impl IMPLEMENTATION.
  METHOD zif_cs08_import_info~get_info.
    " Die bestehende Statistikberechnung als normale Klasse wiederverwenden.
    " Das ist KEIN GET BADI und kein erneuter Framework-Fallback-Aufruf.
    DATA lo_standard TYPE REF TO zif_cs08_import_info.
    lo_standard = NEW zcl_cs08_import_info_std( ).

    lo_standard->get_info(
      EXPORTING
        it_new_customer_ids = it_new_customer_ids
        iv_new_contacts     = iv_new_contacts
        it_issues           = it_issues
      IMPORTING
        es_info             = es_info ).

    " Daran laesst sich die vom Framework gewaehlte Implementierung erkennen.
    es_info-provider = 'Eigene BAdI-Implementierung 08'.
  ENDMETHOD.
ENDCLASS.

