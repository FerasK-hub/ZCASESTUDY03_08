INTERFACE zif_cs08_import_info PUBLIC.

  INTERFACES if_badi_interface.

  TYPES ty_customer_id TYPE c LENGTH 6.
  TYPES tt_customer_ids TYPE SORTED TABLE OF ty_customer_id
    WITH UNIQUE KEY table_line.
  TYPES tt_source_rows TYPE SORTED TABLE OF i WITH UNIQUE KEY table_line.
  TYPES:
    BEGIN OF ty_issue,
      source_row TYPE i,
      company    TYPE string,
      field_name TYPE string,
      severity   TYPE c LENGTH 1,
      error_text TYPE string,
      raw_line   TYPE string,
    END OF ty_issue,
    tt_issues TYPE STANDARD TABLE OF ty_issue WITH EMPTY KEY,
    BEGIN OF ty_info,
      provider          TYPE string,
      new_customers     TYPE i,
      new_contacts      TYPE i,
      error_count       TYPE i,
      warning_count     TYPE i,
      new_customer_ids  TYPE tt_customer_ids,
      error_source_rows TYPE tt_source_rows,
      errors            TYPE tt_issues,
    END OF ty_info.

  " Called before the import commit. Only derive additional information.
  " Implementations must not COMMIT/ROLLBACK or perform external actions.
  METHODS get_info
    IMPORTING it_new_customer_ids TYPE tt_customer_ids
              iv_new_contacts     TYPE i
              it_issues           TYPE tt_issues
    EXPORTING es_info             TYPE ty_info.

ENDINTERFACE.
