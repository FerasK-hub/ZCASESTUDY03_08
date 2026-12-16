CLASS zcl_cs08_import_info_std DEFINITION
  PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_cs08_import_info.
ENDCLASS.


CLASS zcl_cs08_import_info_std IMPLEMENTATION.

  METHOD zif_cs08_import_info~get_info.
    CLEAR es_info.
    es_info-provider = 'Standardimplementierung (Fallback)'.
    es_info-new_customer_ids = it_new_customer_ids.
    es_info-new_customers = lines( it_new_customer_ids ).
    es_info-new_contacts = iv_new_contacts.

    LOOP AT it_issues INTO DATA(ls_issue).
      CASE ls_issue-severity.
        WHEN 'E'.
          APPEND ls_issue TO es_info-errors.
          es_info-error_count += 1.
          IF ls_issue-source_row > 0.
            INSERT ls_issue-source_row INTO TABLE es_info-error_source_rows.
          ENDIF.
        WHEN 'W'.
          es_info-warning_count += 1.
      ENDCASE.
    ENDLOOP.
  ENDMETHOD.

ENDCLASS.

