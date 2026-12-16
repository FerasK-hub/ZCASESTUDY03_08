CLASS zcl_cs08_import DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

    CONSTANTS company_max_length TYPE i VALUE 60.

    TYPES tt_source TYPE STANDARD TABLE OF ztl_00_casestudy
                    WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_parsed,
        source_row   TYPE i,
        raw_line     TYPE string,
        last_name    TYPE string,
        first_name   TYPE string,
        company      TYPE string,
        street       TYPE string,
        postcode     TYPE string,
        city         TYPE string,
        medium       TYPE string,
        value1       TYPE string,
        value2       TYPE string,
        error_text   TYPE string,
        warning_text TYPE string,
      END OF ty_parsed,
      tt_parsed TYPE STANDARD TABLE OF ty_parsed WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_customer,
        group_no   TYPE i,
        last_name  TYPE string,
        first_name TYPE string,
        company    TYPE string,
        street     TYPE string,
        city       TYPE string,
        postcode   TYPE string,
        phone      TYPE string,
        fax        TYPE string,
        email      TYPE string,
        memo       TYPE string,
      END OF ty_customer,
      tt_customers TYPE SORTED TABLE OF ty_customer
        WITH UNIQUE KEY last_name first_name company street city postcode,
      BEGIN OF ty_contact,
        group_no      TYPE i,
        contact_type  TYPE string,
        contact_value TYPE string,
      END OF ty_contact,
      tt_contacts TYPE SORTED TABLE OF ty_contact
        WITH UNIQUE KEY group_no contact_type contact_value,
      BEGIN OF ty_issue,
        source_row TYPE i,
        company    TYPE string,
        field_name TYPE string,
        severity   TYPE c LENGTH 1,
        error_text TYPE string,
        raw_line   TYPE string,
      END OF ty_issue,
      tt_issues TYPE STANDARD TABLE OF ty_issue WITH EMPTY KEY,
      BEGIN OF ty_result,
        customers          TYPE tt_customers,
        contacts           TYPE tt_contacts,
        issues             TYPE tt_issues,
        duplicate_contacts TYPE i,
      END OF ty_result.

    TYPES tt_log TYPE STANDARD TABLE OF zcs08_importlog WITH EMPTY KEY.

    METHODS read_source
      RETURNING VALUE(rt_source) TYPE tt_source.

    METHODS parse_source
      IMPORTING it_source        TYPE tt_source
      RETURNING VALUE(rt_parsed) TYPE tt_parsed.

    METHODS parse_line
      IMPORTING iv_line          TYPE string
      RETURNING VALUE(rs_parsed) TYPE ty_parsed.

    METHODS process_rows
      IMPORTING it_rows          TYPE tt_parsed
      RETURNING VALUE(rs_result) TYPE ty_result.

    METHODS is_valid_email
      IMPORTING iv_email        TYPE string
      RETURNING VALUE(rv_valid) TYPE abap_bool.

    METHODS build_log_rows
      IMPORTING it_issues     TYPE tt_issues
                iv_run_uuid   TYPE zcs08_importlog-run_uuid
      RETURNING VALUE(rt_log) TYPE tt_log.

    " Inserts only. The caller owns COMMIT WORK / ROLLBACK WORK.
    METHODS persist_issues
      IMPORTING it_issues          TYPE tt_issues
      RETURNING VALUE(rv_run_uuid) TYPE zcs08_importlog-run_uuid
      RAISING   zcx_cs08_import.

    TYPES tt_messages TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_assignment,
        group_no   TYPE i,
        customerid TYPE zcs08_customers-customerid,
      END OF ty_assignment,
      tt_assignments TYPE SORTED TABLE OF ty_assignment WITH UNIQUE KEY group_no,
      BEGIN OF ty_run_summary,
        source_rows        TYPE i,
        result             TYPE ty_result,
        new_customers      TYPE i,
        existing_customers TYPE i,
        changed_customers  TYPE i,
        new_contacts       TYPE i,
        mapping            TYPE tt_assignments,
        run_uuid           TYPE zcs08_importlog-run_uuid,
        totals_read        TYPE abap_bool,
        total_customers    TYPE i,
        total_contacts     TYPE i,
        saved_log_entries  TYPE i,
        diagnostics        TYPE tt_messages,
        badi_info          TYPE zif_cs08_import_info=>ty_info,
      END OF ty_run_summary.

    " Standalone transaction entry point, shared by F9 and Application Jobs.
    " Performs COMMIT / ROLLBACK; do not call from a RAP behavior handler.
    METHODS run_import
      RETURNING VALUE(rs_run) TYPE ty_run_summary
      RAISING   zcx_cs08_import.

  PRIVATE SECTION.
    METHODS add_issue
      IMPORTING is_row      TYPE ty_parsed
                iv_field    TYPE string
                iv_message  TYPE string
                iv_severity TYPE c DEFAULT 'E'
      CHANGING  ct_issues   TYPE tt_issues.

    METHODS process_contact
      IMPORTING is_row        TYPE ty_parsed
      CHANGING  cs_customer   TYPE ty_customer
                ct_contacts   TYPE tt_contacts
                ct_seen       TYPE tt_contacts
                ct_issues     TYPE tt_issues
                cv_duplicates TYPE i.

ENDCLASS.


CLASS zcl_cs08_import IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    TRY.
        DATA(ls_run) = run_import( ).
      CATCH zcx_cs08_import INTO DATA(lx_run).
        out->write( lx_run->error_text ).
        RETURN.
    ENDTRY.

    out->write( |Quellzeilen: { ls_run-source_rows }| ).
    out->write( |Kunden: { lines( ls_run-result-customers ) }| ).
    out->write( |Zusaetzliche Kontakte: { lines( ls_run-result-contacts ) }| ).
    out->write( |Identische Kontaktwiederholungen: { ls_run-result-duplicate_contacts }| ).
    out->write( |Hinweise / Fehler: { lines( ls_run-result-issues ) }| ).
    out->write( 'GROUP_NO ist nur eine interne Zuordnung, keine Kundennummer.' ).

    DATA(lt_customers) = VALUE tt_customers(
      FOR ls_customer IN ls_run-result-customers FROM 1 TO 20 ( ls_customer ) ).
    DATA(lt_contacts) = VALUE tt_contacts(
      FOR ls_contact IN ls_run-result-contacts FROM 1 TO 20 ( ls_contact ) ).
    DATA(lt_issues) = VALUE tt_issues(
      FOR ls_issue IN ls_run-result-issues FROM 1 TO 20 ( ls_issue ) ).
    out->write( data = lt_customers name = 'Kunden - erste 20' ).
    out->write( data = lt_contacts name = 'Zusatzkontakte - erste 20' ).
    out->write( data = lt_issues name = 'Hinweise / Fehler - erste 20' ).
    out->write( |Neue Kunden gespeichert: { ls_run-new_customers }| ).
    out->write( |Bestehende Kunden erkannt: { ls_run-existing_customers }| ).
    out->write( |Bestehende Kunden ergaenzt: { ls_run-changed_customers }| ).
    out->write( |Neue Zusatzkontakte gespeichert: { ls_run-new_contacts }| ).
    out->write( data = ls_run-mapping name = 'Gruppe -> echte Kundennummer' ).
    IF ls_run-totals_read = abap_true.
      out->write( |Gesamtbestand Kunden: { ls_run-total_customers }| ).
      out->write( |Gesamtbestand Zusatzkontakte: { ls_run-total_contacts }| ).
      out->write( |Protokolleintraege dieses Laufs: { ls_run-saved_log_entries }| ).
    ENDIF.
    IF ls_run-run_uuid IS NOT INITIAL.
      out->write( data = ls_run-run_uuid name = 'RUN_UUID' ).
    ENDIF.
    out->write( |BAdI-Anbieter: { ls_run-badi_info-provider }| ).
    out->write( |BAdI - neue Kunden: { ls_run-badi_info-new_customers }| ).
    out->write( |BAdI - neue Zusatzkontakte: { ls_run-badi_info-new_contacts }| ).
    out->write( |BAdI - Fehlermeldungen: { ls_run-badi_info-error_count }| ).
    out->write( |BAdI - Warnungen: { ls_run-badi_info-warning_count }| ).
    out->write( data = ls_run-badi_info-new_customer_ids name = 'BAdI - neue Kundennummern' ).
    out->write( data = ls_run-badi_info-error_source_rows name = 'BAdI - fehlerhafte Quellzeilen' ).
    out->write( data = ls_run-badi_info-errors name = 'BAdI - Fehlertabelle' ).

    LOOP AT ls_run-diagnostics INTO DATA(lv_diagnostic).
      out->write( lv_diagnostic ).
    ENDLOOP.
  ENDMETHOD.


  METHOD run_import.
    DATA lo_lock TYPE REF TO if_abap_lock_object.
    DATA lv_locked TYPE abap_bool.
    DATA lv_committed TYPE abap_bool.
    DATA lv_failure TYPE string.
    DATA lo_cause TYPE REF TO cx_root.
    DATA ls_plan TYPE zcl_cs08_customer_store=>ty_plan.
    DATA lo_info_badi TYPE REF TO zbadi_cs08_import_info.
    DATA lt_badi_ids TYPE zif_cs08_import_info=>tt_customer_ids.
    DATA lt_badi_issues TYPE zif_cs08_import_info=>tt_issues.
    DATA lv_failure_area TYPE string VALUE 'PERSISTENCE'.

    TRY.
        DATA(lt_source) = read_source( ).
        rs_run-source_rows = lines( lt_source ).
        DATA(lt_parsed) = parse_source( lt_source ).
        rs_run-result = process_rows( lt_parsed ).

        lo_lock = cl_abap_lock_object_factory=>get_instance( 'EZCS08_IMP' ).
        lo_lock->enqueue( ).
        lv_locked = abap_true.

        DATA(lo_store) = NEW zcl_cs08_customer_store( ).
        ls_plan = lo_store->save( rs_run-result ).
        APPEND LINES OF ls_plan-issues TO rs_run-result-issues.

        " Extension point for additional information. The transaction is
        " still open; implementations must not COMMIT/ROLLBACK themselves.
        lv_failure_area = 'BADI'.
        LOOP AT ls_plan-new_customers INTO DATA(ls_new_customer).
          INSERT ls_new_customer-customerid INTO TABLE lt_badi_ids.
        ENDLOOP.
        lt_badi_issues = CORRESPONDING #( rs_run-result-issues ).
        DATA(lv_badi_new_contacts) = lines( ls_plan-new_contacts ).
        GET BADI lo_info_badi.
        CALL BADI lo_info_badi->get_info
          EXPORTING
            it_new_customer_ids = lt_badi_ids
            iv_new_contacts     = lv_badi_new_contacts
            it_issues           = lt_badi_issues
          IMPORTING
            es_info             = rs_run-badi_info.
        lv_failure_area = 'PERSISTENCE'.

        IF rs_run-result-issues IS NOT INITIAL.
          rs_run-run_uuid = persist_issues( rs_run-result-issues ).
        ENDIF.
        COMMIT WORK.
        lv_committed = abap_true.
      CATCH zcx_cs08_import INTO DATA(lx_store).
        lv_failure = lx_store->error_text.
        lo_cause = lx_store.
        ROLLBACK WORK.
      CATCH cx_root INTO DATA(lx_other).
        lv_failure = lx_other->get_text( ).
        lo_cause = lx_other.
        ROLLBACK WORK.
    ENDTRY.

    IF lv_locked = abap_true.
      TRY.
          lo_lock->dequeue( ).
        CATCH cx_root INTO DATA(lx_unlock).
          APPEND |Sperrfreigabe pruefen: { lx_unlock->get_text( ) }|
            TO rs_run-diagnostics.
      ENDTRY.
    ENDIF.

    IF lv_committed = abap_false.
      APPEND VALUE #( field_name = lv_failure_area severity = 'E'
        error_text = lv_failure ) TO rs_run-result-issues.
      TRY.
          rs_run-run_uuid = persist_issues( rs_run-result-issues ).
          COMMIT WORK.
          lv_failure = |Keine Kunden-/Kontaktaenderungen gespeichert: { lv_failure }. Fehlerprotokoll RUN_UUID: { rs_run-run_uuid }|.
        CATCH zcx_cs08_import INTO DATA(lx_failure_log).
          ROLLBACK WORK.
          lv_failure = |Keine Kunden-/Kontaktaenderungen gespeichert: { lv_failure }. Auch Fehlerprotokoll fehlgeschlagen: { lx_failure_log->error_text }|.
      ENDTRY.
      RAISE EXCEPTION TYPE zcx_cs08_import
        EXPORTING
          iv_text  = lv_failure
          previous = lo_cause.
    ENDIF.

    rs_run-new_customers = lines( ls_plan-new_customers ).
    rs_run-existing_customers = ls_plan-existing_customers.
    rs_run-changed_customers = lines( ls_plan-changed_customers ).
    rs_run-new_contacts = lines( ls_plan-new_contacts ).
    rs_run-mapping = CORRESPONDING #( ls_plan-mapping ).

    " Verification runs after commit. Its failure cannot undo saved data.
    TRY.
        SELECT FROM zcs08_customers FIELDS COUNT( * ) INTO @rs_run-total_customers.
        SELECT FROM zcs08_contacts FIELDS COUNT( * ) INTO @rs_run-total_contacts.
        IF rs_run-run_uuid IS NOT INITIAL.
          SELECT FROM zcs08_importlog FIELDS COUNT( * )
            WHERE run_uuid = @rs_run-run_uuid INTO @rs_run-saved_log_entries.
        ENDIF.
        rs_run-totals_read = abap_true.
      CATCH cx_root INTO DATA(lx_check).
        APPEND |Daten sind gespeichert; Bestandspruefung fehlgeschlagen: { lx_check->get_text( ) }|
          TO rs_run-diagnostics.
    ENDTRY.
  ENDMETHOD.


  METHOD read_source.
    " Read the source in a stable order. No source or target data is changed.
    SELECT FROM ztl_00_casestudy
      FIELDS *
      ORDER BY PRIMARY KEY
      INTO TABLE @rt_source.
  ENDMETHOD.


  METHOD parse_source.
    LOOP AT it_source INTO DATA(ls_source).
      DATA(lv_source_row) = sy-tabix.
      DATA(lv_raw) = CONV string( ls_source-import ).
      DATA(ls_parsed) = parse_line( lv_raw ).

      " Recover only the known defect: one extra final quote after
      " a numeric phone/fax field. Retry strict parsing first.
      IF ls_parsed-error_text IS NOT INITIAL AND strlen( lv_raw ) >= 2.
        DATA(lv_tail) = substring( val = lv_raw off = strlen( lv_raw ) - 2 ).
        IF lv_tail = '""'.
          DATA(ls_candidate) = parse_line(
            substring( val = lv_raw len = strlen( lv_raw ) - 1 ) ).
          DATA(lv_medium) = to_upper( condense( ls_candidate-medium ) ).

          IF ls_candidate-error_text IS INITIAL
             AND ls_candidate-value2 IS NOT INITIAL
             AND ( lv_medium IS INITIAL OR lv_medium = 'PHONE'
                   OR lv_medium = 'TELEFON' OR lv_medium = 'FAX'
                   OR lv_medium = 'TELEFAX' ).
            FIND FIRST OCCURRENCE OF PCRE '^[0-9][0-9 /().+-]*$'
              IN ls_candidate-value2 MATCH LENGTH DATA(lv_phone_length).
            IF sy-subrc = 0 AND lv_phone_length = strlen( ls_candidate-value2 ).
              ls_parsed = ls_candidate.
              ls_parsed-raw_line = lv_raw.
              MESSAGE i001(zcs08_implog) INTO ls_parsed-warning_text.
            ENDIF.
          ENDIF.
        ENDIF.
      ENDIF.

      ls_parsed-source_row = lv_source_row.
      APPEND ls_parsed TO rt_parsed.
    ENDLOOP.
  ENDMETHOD.


  METHOD parse_line.
    rs_parsed-raw_line = iv_line.
    DATA lt_fields TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    DATA(lv_rest) = iv_line.

    DO.
      " Read a complete quoted or unquoted field and its delimiter.
      " Quotes inside a quoted field are escaped as two quotes.
      FIND FIRST OCCURRENCE OF PCRE
        '^("(?:[^"]|"")*"|[^";]*)(;|$)'
        IN lv_rest
        MATCH LENGTH DATA(lv_length)
        SUBMATCHES DATA(lv_token) DATA(lv_separator).

      IF sy-subrc <> 0.
        MESSAGE i002(zcs08_implog) INTO rs_parsed-error_text.
        RETURN.
      ENDIF.

      IF lv_token CP '"*'.
        lv_token = substring(
          val = lv_token
          off = 1
          len = strlen( lv_token ) - 2 ).
        REPLACE ALL OCCURRENCES OF '""' IN lv_token WITH '"'.
      ENDIF.

      APPEND lv_token TO lt_fields.

      IF lv_separator IS INITIAL.
        IF lv_length <> strlen( lv_rest ).
          MESSAGE i003(zcs08_implog) INTO rs_parsed-error_text.
          RETURN.
        ENDIF.
        EXIT.
      ENDIF.

      " An empty remainder is deliberately parsed once more:
      " a trailing semicolon represents a final empty field.
      lv_rest = substring( val = lv_rest off = lv_length ).
    ENDDO.

    IF lines( lt_fields ) <> 7.
      DATA(lv_field_count) = lines( lt_fields ).
      MESSAGE i004(zcs08_implog) WITH lv_field_count INTO rs_parsed-error_text.
      RETURN.
    ENDIF.

    rs_parsed-company  = lt_fields[ 1 ].
    rs_parsed-street   = lt_fields[ 2 ].
    rs_parsed-postcode = lt_fields[ 3 ].
    rs_parsed-city     = lt_fields[ 4 ].
    rs_parsed-medium   = lt_fields[ 5 ].
    rs_parsed-value1   = lt_fields[ 6 ].
    rs_parsed-value2   = lt_fields[ 7 ].
  ENDMETHOD.


  METHOD process_rows.
    DATA lt_seen TYPE tt_contacts.

    LOOP AT it_rows INTO DATA(ls_row).
      IF ls_row-source_row = 0.
        ls_row-source_row = sy-tabix.
      ENDIF.

      IF ls_row-error_text IS NOT INITIAL.
        add_issue( EXPORTING is_row = ls_row iv_field = 'CSV'
                            iv_message = ls_row-error_text
                   CHANGING ct_issues = rs_result-issues ).
        CONTINUE.
      ENDIF.

      IF ls_row-warning_text IS NOT INITIAL.
        add_issue( EXPORTING is_row = ls_row iv_field = 'CSV'
                            iv_message = ls_row-warning_text iv_severity = 'W'
                   CHANGING ct_issues = rs_result-issues ).
      ENDIF.

      DATA(lv_field) = VALUE string( ).
      DATA(lv_error) = VALUE string( ).

      IF ls_row-company IS INITIAL AND ls_row-last_name IS INITIAL
         AND ls_row-first_name IS INITIAL AND ls_row-street IS INITIAL
         AND ls_row-city IS INITIAL AND ls_row-postcode IS INITIAL.
        lv_field = 'ADRESSE'.
        MESSAGE i005(zcs08_implog) INTO lv_error.
      ELSEIF strlen( ls_row-company ) > company_max_length.
        lv_field = 'COMPANY'.
        MESSAGE i006(zcs08_implog) WITH company_max_length INTO lv_error.
      ELSEIF strlen( ls_row-last_name ) > 25.
        lv_field = 'LAST_NAME'.
        MESSAGE i007(zcs08_implog) INTO lv_error.
      ELSEIF strlen( ls_row-first_name ) > 20.
        lv_field = 'FIRST_NAME'.
        MESSAGE i008(zcs08_implog) INTO lv_error.
      ELSEIF strlen( ls_row-street ) > 50.
        lv_field = 'STREET'.
        MESSAGE i009(zcs08_implog) INTO lv_error.
      ELSEIF strlen( ls_row-city ) > 30.
        lv_field = 'CITY'.
        MESSAGE i010(zcs08_implog) INTO lv_error.
      ELSEIF strlen( ls_row-postcode ) > 8.
        lv_field = 'POSTCODE'.
        MESSAGE i011(zcs08_implog) INTO lv_error.
      ENDIF.

      IF lv_error IS NOT INITIAL.
        add_issue( EXPORTING is_row = ls_row iv_field = lv_field
                            iv_message = lv_error
                   CHANGING ct_issues = rs_result-issues ).
        CONTINUE.
      ENDIF.

      " Compare all six address fields exactly; do not guess person names.
      READ TABLE rs_result-customers ASSIGNING FIELD-SYMBOL(<customer>)
        WITH TABLE KEY last_name  = ls_row-last_name
                       first_name = ls_row-first_name
                       company    = ls_row-company
                       street     = ls_row-street
                       city       = ls_row-city
                       postcode   = ls_row-postcode.

      IF sy-subrc <> 0.
        DATA(ls_new) = CORRESPONDING ty_customer( ls_row ).
        ls_new-group_no = lines( rs_result-customers ) + 1.
        INSERT ls_new INTO TABLE rs_result-customers ASSIGNING <customer>.
      ENDIF.

      " A sorted-table row has protected key components. Do not pass
      " the entire row to a CHANGING reference parameter.
      DATA(ls_work) = <customer>.

      process_contact(
        EXPORTING is_row = ls_row
        CHANGING cs_customer = ls_work
                 ct_contacts = rs_result-contacts
                 ct_seen = lt_seen
                 ct_issues = rs_result-issues
                 cv_duplicates = rs_result-duplicate_contacts ).

      " Write back only non-key components, preserving the address key.
      <customer>-phone = ls_work-phone.
      <customer>-fax   = ls_work-fax.
      <customer>-email = ls_work-email.
      <customer>-memo  = ls_work-memo.
    ENDLOOP.
  ENDMETHOD.


  METHOD process_contact.
    DATA lv_type TYPE string.
    DATA lv_value TYPE string.
    DATA(lv_medium) = to_upper( condense( is_row-medium ) ).
    DATA(lv_value1) = condense( is_row-value1 ).
    DATA(lv_value2) = condense( is_row-value2 ).

    CASE lv_medium.
      WHEN `` OR 'PHONE' OR 'TELEFON'.
        lv_type = 'PHONE'.
      WHEN 'FAX' OR 'TELEFAX'.
        lv_type = 'FAX'.
      WHEN 'EMAIL' OR 'E-MAIL'.
        lv_type = 'EMAIL'.
      WHEN OTHERS.
        MESSAGE i012(zcs08_implog) WITH is_row-medium INTO DATA(lv_log_text_012).
        add_issue( EXPORTING is_row = is_row iv_field = 'MEDIUM'
                     iv_message = lv_log_text_012
                   CHANGING ct_issues = ct_issues ).
        RETURN.
    ENDCASE.

    IF lv_type = 'EMAIL'.
      lv_value = lv_value1.
      IF lv_value2 IS NOT INITIAL.
        MESSAGE i013(zcs08_implog) INTO DATA(lv_log_text_013).
        add_issue( EXPORTING is_row = is_row iv_field = 'VALUE2'
                     iv_message = lv_log_text_013
                   CHANGING ct_issues = ct_issues ).
      ENDIF.
    ELSEIF lv_value1 IS NOT INITIAL AND lv_value2 IS NOT INITIAL.
      lv_value = |{ lv_value1 }/{ lv_value2 }|.
    ELSEIF lv_value1 IS NOT INITIAL.
      lv_value = lv_value1.
    ELSE.
      lv_value = lv_value2.
    ENDIF.

    IF lv_value IS INITIAL.
      RETURN.
    ENDIF.

    DATA(ls_contact) = VALUE ty_contact(
      group_no = cs_customer-group_no
      contact_type = lv_type contact_value = lv_value ).

    IF lv_type = 'EMAIL' AND is_valid_email( lv_value ) = abap_false.
      MESSAGE i014(zcs08_implog) WITH lv_value INTO DATA(lv_log_text_014).
      add_issue( EXPORTING is_row = is_row iv_field = 'EMAIL'
                   iv_message = lv_log_text_014
                 CHANGING ct_issues = ct_issues ).

      " Keep each invalid address only once in the customer's memo.
      INSERT ls_contact INTO TABLE ct_seen.
      IF sy-subrc = 0.
        DATA(lv_note) = |Ungueltige E-Mail: { lv_value }|.
        DATA(lv_memo) = COND string(
          WHEN cs_customer-memo IS INITIAL THEN lv_note
          ELSE |{ cs_customer-memo }; { lv_note }| ).
        IF strlen( lv_memo ) <= 255.
          cs_customer-memo = lv_memo.
        ELSE.
          MESSAGE i015(zcs08_implog) INTO DATA(lv_log_text_015).
          add_issue( EXPORTING is_row = is_row iv_field = 'MEMO'
                       iv_message = lv_log_text_015
                     CHANGING ct_issues = ct_issues ).
        ENDIF.
      ELSE.
        cv_duplicates += 1.
      ENDIF.
      RETURN.
    ENDIF.

    IF strlen( lv_value ) > 255.
      MESSAGE i016(zcs08_implog) INTO DATA(lv_log_text_016).
      add_issue( EXPORTING is_row = is_row iv_field = lv_type
                   iv_message = lv_log_text_016
                 CHANGING ct_issues = ct_issues ).
      RETURN.
    ENDIF.

    INSERT ls_contact INTO TABLE ct_seen.
    IF sy-subrc <> 0.
      cv_duplicates += 1.
      RETURN.
    ENDIF.

    DATA(lv_main) = SWITCH string( lv_type
      WHEN 'PHONE' THEN cs_customer-phone
      WHEN 'FAX' THEN cs_customer-fax
      WHEN 'EMAIL' THEN cs_customer-email ).
    DATA(lv_main_length) = COND i( WHEN lv_type = 'EMAIL' THEN 60 ELSE 15 ).

    IF lv_main IS INITIAL AND strlen( lv_value ) <= lv_main_length.
      CASE lv_type.
        WHEN 'PHONE'. cs_customer-phone = lv_value.
        WHEN 'FAX'.   cs_customer-fax = lv_value.
        WHEN 'EMAIL'. cs_customer-email = lv_value.
      ENDCASE.
    ELSE.
      INSERT ls_contact INTO TABLE ct_contacts.
      IF lv_main IS INITIAL.
        MESSAGE i017(zcs08_implog) WITH lv_main_length INTO DATA(lv_log_text_017).
        add_issue( EXPORTING is_row = is_row iv_field = lv_type
                     iv_message = lv_log_text_017
                   CHANGING ct_issues = ct_issues ).
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD is_valid_email.
    " Practical syntax check for unquoted ASCII email addresses.
    " This does not verify whether a mailbox exists.
    IF iv_email IS INITIAL OR strlen( iv_email ) > 254.
      RETURN.
    ENDIF.

    DATA(lv_pattern) =
      '^[A-Za-z0-9!#$%&''*+/=?^_`{|}~-]+' &&
      '(?:\.[A-Za-z0-9!#$%&''*+/=?^_`{|}~-]+)*@' &&
      '[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?' &&
      '(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+$'.

    FIND FIRST OCCURRENCE OF PCRE lv_pattern IN iv_email
      MATCH LENGTH DATA(lv_match_length).
    IF sy-subrc <> 0 OR lv_match_length <> strlen( iv_email ).
      RETURN.
    ENDIF.

    DATA lv_local TYPE string.
    DATA lv_domain TYPE string.
    SPLIT iv_email AT '@' INTO lv_local lv_domain.
    rv_valid = xsdbool( strlen( lv_local ) <= 64
                       AND strlen( lv_domain ) <= 253 ).
  ENDMETHOD.


  METHOD build_log_rows.
    DATA lv_entry_no TYPE i.
    DATA(lv_created_at) = utclong_current( ).

    LOOP AT it_issues INTO DATA(ls_issue).
      lv_entry_no += 1.

      " The overview texts have a limit; the original row remains complete.
      DATA(lv_company) = ls_issue-company.
      IF strlen( lv_company ) > 1333.
        lv_company = substring( val = lv_company len = 1280 ) &&
          '... [Vollstaendiger Originalwert in RAW_LINE]'.
      ENDIF.
      DATA(lv_message) = ls_issue-error_text.
      IF strlen( lv_message ) > 1333.
        lv_message = substring( val = lv_message len = 1280 ) &&
          '... [Originaldaten in RAW_LINE]'.
      ENDIF.

      APPEND VALUE #(
        run_uuid = iv_run_uuid entry_no = lv_entry_no
        created_at = lv_created_at created_by = sy-uname
        source_table = 'ZTL_00_CASESTUDY'
        source_row = ls_issue-source_row
        severity = ls_issue-severity status = 'O'
        field_name = ls_issue-field_name
        company = lv_company error_text = lv_message
        raw_line = ls_issue-raw_line ) TO rt_log.
    ENDLOOP.
  ENDMETHOD.


  METHOD persist_issues.
    IF it_issues IS INITIAL.
      RETURN.
    ENDIF.

    TRY.
        rv_run_uuid = cl_system_uuid=>create_uuid_x16_static( ).
        DATA(lt_log) = build_log_rows(
          it_issues = it_issues iv_run_uuid = rv_run_uuid ).

        INSERT zcs08_importlog FROM TABLE @lt_log.
        IF sy-subrc <> 0 OR sy-dbcnt <> lines( lt_log ).
          RAISE EXCEPTION TYPE zcx_cs08_import
            EXPORTING
              iv_text = 'Protokolleintraege wurden nicht vollstaendig eingefuegt'.
        ENDIF.
      CATCH cx_uuid_error INTO DATA(lx_uuid).
        RAISE EXCEPTION TYPE zcx_cs08_import
          EXPORTING
            iv_text  = |Importlauf-ID konnte nicht erzeugt werden: { lx_uuid->get_text( ) }|
            previous = lx_uuid.
      CATCH cx_sy_open_sql_db INTO DATA(lx_sql).
        RAISE EXCEPTION TYPE zcx_cs08_import
          EXPORTING
            iv_text  = |Protokoll konnte nicht gespeichert werden: { lx_sql->get_text( ) }|
            previous = lx_sql.
    ENDTRY.
  ENDMETHOD.


  METHOD add_issue.
    APPEND VALUE #( source_row = is_row-source_row
                    company = is_row-company
                    field_name = iv_field severity = iv_severity
                    error_text = iv_message
                    raw_line = is_row-raw_line ) TO ct_issues.
  ENDMETHOD.

ENDCLASS.

