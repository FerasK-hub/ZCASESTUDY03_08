CLASS zcl_cs08_import_job DEFINITION
  PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_apj_rt_run.

  PRIVATE SECTION.
    METHODS add_text
      IMPORTING io_log  TYPE REF TO if_bali_log
                iv_text TYPE string
                iv_kind TYPE c DEFAULT 'S'
      RAISING   cx_bali_runtime.
ENDCLASS.


CLASS zcl_cs08_import_job IMPLEMENTATION.

  METHOD if_apj_rt_run~execute.
    TRY.
        DATA(lo_log) = cl_bali_log=>create_with_header(
          header = cl_bali_header_setter=>create(
            object = 'ZCS08_IMPORT' subobject = 'RUN'
            external_id = 'Kundenimport 08' ) ).
        add_text( io_log = lo_log iv_text = 'Kundenimport gestartet.' ).
        " Check the log setup before the import can change customer data.
        " The service connection does not commit the import transaction.
        cl_bali_log_db=>get_instance( )->save_log_2nd_db_connection(
          log = lo_log assign_to_current_appl_job = abap_true ).
      CATCH cx_bali_runtime INTO DATA(lx_start_log).
        RAISE EXCEPTION TYPE cx_apj_rt_content
          EXPORTING
            previous = lx_start_log.
    ENDTRY.

    TRY.
        DATA(lo_import) = NEW zcl_cs08_import( ).
        DATA(ls_run) = lo_import->run_import( ).
      CATCH zcx_cs08_import INTO DATA(lx_import).
        TRY.
            add_text( io_log = lo_log iv_kind = 'E'
              iv_text = lx_import->error_text ).
            cl_bali_log_db=>get_instance( )->save_log_2nd_db_connection(
              log = lo_log assign_to_current_appl_job = abap_true ).
          CATCH cx_bali_runtime INTO DATA(lx_error_log).
            " Keep both causes. The import already attempted its own durable
            " failure protocol before raising the exception.
            DATA(lx_combined) = NEW zcx_cs08_import(
              iv_text = |{ lx_import->error_text }; Jobprotokoll ebenfalls fehlgeschlagen: { lx_error_log->get_text( ) }|
              previous = lx_import ).
            RAISE EXCEPTION TYPE cx_apj_rt_content
              EXPORTING
                previous = lx_combined.
        ENDTRY.
        " Never swallow technical import errors: the job must fail visibly.
        RAISE EXCEPTION TYPE cx_apj_rt_content
          EXPORTING
            previous = lx_import.
    ENDTRY.

    TRY.
        add_text( io_log = lo_log
          iv_text = |Import gespeichert. Quellzeilen: { ls_run-source_rows }; erkannte Kunden: { lines( ls_run-result-customers ) }.| ).
        add_text( io_log = lo_log
          iv_text = |Neue Kunden: { ls_run-new_customers }; bestehende Kunden: { ls_run-existing_customers }; ergaenzte Kunden: { ls_run-changed_customers }.| ).
        add_text( io_log = lo_log
          iv_text = |Neue Zusatzkontakte: { ls_run-new_contacts }; identische Kontaktwiederholungen in der Quelle: { ls_run-result-duplicate_contacts }.| ).
        IF ls_run-totals_read = abap_true.
          add_text( io_log = lo_log
            iv_text = |Gesamtbestand Kunden: { ls_run-total_customers }; Zusatzkontakte: { ls_run-total_contacts }.| ).
        ENDIF.

        IF ls_run-run_uuid IS NOT INITIAL.
          add_text( io_log = lo_log
            iv_text = |Details in ZCS08_IMPORTLOG; RUN_UUID: { ls_run-run_uuid }.| ).
        ENDIF.
        LOOP AT ls_run-result-issues INTO DATA(ls_issue).
          add_text( io_log = lo_log iv_kind = ls_issue-severity
            iv_text = |Quellzeile { ls_issue-source_row }, { ls_issue-field_name }: { ls_issue-error_text }| ).
        ENDLOOP.
        LOOP AT ls_run-diagnostics INTO DATA(lv_diagnostic).
          add_text( io_log = lo_log iv_kind = 'W' iv_text = lv_diagnostic ).
        ENDLOOP.
        add_text( io_log = lo_log
          iv_text = 'Import technisch abgeschlossen. Fachliche Hinweise/Fehler bitte im Protokoll pruefen.' ).
        cl_bali_log_db=>get_instance( )->save_log_2nd_db_connection(
          log = lo_log assign_to_current_appl_job = abap_true ).
      CATCH cx_bali_runtime INTO DATA(lx_final_log).
        " run_import already committed. Do not claim a rollback here.
        DATA(lx_saved) = NEW zcx_cs08_import(
          iv_text = |Importdaten sind gespeichert; Abschluss des Jobprotokolls fehlgeschlagen: { lx_final_log->get_text( ) }|
          previous = lx_final_log ).
        RAISE EXCEPTION TYPE cx_apj_rt_content
          EXPORTING
            previous = lx_saved.
    ENDTRY.
  ENDMETHOD.


  METHOD add_text.
    " Free texts have a bounded length. Split long diagnostics explicitly
    " instead of silently truncating the import error message.
    DATA(lv_remaining) = iv_text.
    WHILE lv_remaining IS NOT INITIAL.
      DATA(lv_length) = nmin( val1 = strlen( lv_remaining ) val2 = 200 ).
      DATA(lv_part) = substring( val = lv_remaining len = lv_length ).
      lv_remaining = substring( val = lv_remaining off = lv_length ).

      CASE iv_kind.
        WHEN 'E'.
          io_log->add_item( item = cl_bali_free_text_setter=>create(
            severity = if_bali_constants=>c_severity_error
            text = CONV #( lv_part ) ) ).
        WHEN 'W'.
          io_log->add_item( item = cl_bali_free_text_setter=>create(
            severity = if_bali_constants=>c_severity_warning
            text = CONV #( lv_part ) ) ).
        WHEN OTHERS.
          io_log->add_item( item = cl_bali_free_text_setter=>create(
            severity = if_bali_constants=>c_severity_status
            text = CONV #( lv_part ) ) ).
      ENDCASE.
    ENDWHILE.
  ENDMETHOD.

ENDCLASS.

