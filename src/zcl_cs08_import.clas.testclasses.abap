*"* use this source file for your ABAP unit test classes
" Paste into the Test Classes tab of ZCL_CS08_IMPORT.
CLASS ltc_import DEFINITION FINAL FOR TESTING
  DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS email_validation FOR TESTING.
    METHODS merge_contacts FOR TESTING.
    METHODS invalid_email_to_memo FOR TESTING.
    METHODS company_length_boundary FOR TESTING.
    METHODS recover_extra_quote FOR TESTING.
    METHODS reject_other_quote_errors FOR TESTING.
    METHODS log_rows_keep_original FOR TESTING.
ENDCLASS.


CLASS ltc_import IMPLEMENTATION.

  METHOD email_validation.
    TYPES:
      BEGIN OF ty_case,
        email TYPE string,
        valid TYPE abap_bool,
      END OF ty_case.
    DATA lt_cases TYPE STANDARD TABLE OF ty_case WITH EMPTY KEY.
    lt_cases = VALUE #(
      ( email = 'kunde@example.com' valid = abap_true )
      ( email = 'vorname.nachname@example.org' valid = abap_true )
      ( email = 'kunde+shop@example.net' valid = abap_true )
      ( email = 'kunde.example.com' valid = abap_false )
      ( email = 'kunde@@example.com' valid = abap_false )
      ( email = 'kunde name@example.com' valid = abap_false )
      ( email = 'kunde..name@example.com' valid = abap_false )
      ( email = 'kunde@-example.com' valid = abap_false ) ).

    DATA(lo_import) = NEW zcl_cs08_import( ).
    LOOP AT lt_cases INTO DATA(ls_case).
      cl_abap_unit_assert=>assert_equals(
        exp = ls_case-valid
        act = lo_import->is_valid_email( ls_case-email )
        msg = |E-Mail: { ls_case-email }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD merge_contacts.
    DATA(lt_rows) = VALUE zcl_cs08_import=>tt_parsed(
      company = 'Beispiel GmbH' street = 'Testweg 1'
      postcode = '22000' city = 'Hamburg'
      ( value1 = '040' value2 = '1001' )
      ( value1 = '040' value2 = '1001' )
      ( value1 = '040' value2 = '1002' )
      ( value1 = '040' value2 = '1003' )
      ( medium = 'Telefax' value1 = '040' value2 = '9000' )
      ( medium = 'Email' value1 = 'erste@example.com' )
      ( medium = 'Email' value1 = 'zweite@example.com' ) ).

    DATA(lo_import) = NEW zcl_cs08_import( ).
    DATA(ls_result) = lo_import->process_rows( lt_rows ).

    cl_abap_unit_assert=>assert_equals(
      exp = 1 act = lines( ls_result-customers ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 3 act = lines( ls_result-contacts ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 1 act = ls_result-duplicate_contacts ).
    cl_abap_unit_assert=>assert_initial( ls_result-issues ).

    DATA(ls_customer) = ls_result-customers[ 1 ].
    cl_abap_unit_assert=>assert_equals(
      exp = 1 act = ls_customer-group_no ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'Beispiel GmbH' act = ls_customer-company ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'Testweg 1' act = ls_customer-street ).
    cl_abap_unit_assert=>assert_equals(
      exp = '22000' act = ls_customer-postcode ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'Hamburg' act = ls_customer-city ).
    cl_abap_unit_assert=>assert_equals(
      exp = '040/1001' act = ls_customer-phone ).
    cl_abap_unit_assert=>assert_equals(
      exp = '040/9000' act = ls_customer-fax ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'erste@example.com' act = ls_customer-email ).
    cl_abap_unit_assert=>assert_initial( ls_customer-memo ).

    cl_abap_unit_assert=>assert_true( xsdbool( line_exists(
      ls_result-contacts[ group_no = 1 contact_type = 'PHONE'
                         contact_value = '040/1002' ] ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists(
      ls_result-contacts[ group_no = 1 contact_type = 'PHONE'
                         contact_value = '040/1003' ] ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists(
      ls_result-contacts[ group_no = 1 contact_type = 'EMAIL'
                         contact_value = 'zweite@example.com' ] ) ) ).
  ENDMETHOD.


  METHOD company_length_boundary.
    DATA(lv_length) = zcl_cs08_import=>company_max_length.

    DATA(lt_rows) = VALUE zcl_cs08_import=>tt_parsed(
      street = 'Testweg 1' postcode = '22000' city = 'Hamburg'
      ( company = repeat( val = 'A' occ = lv_length ) )
      ( company = repeat( val = 'B' occ = lv_length + 1 ) ) ).

    DATA(lo_import) = NEW zcl_cs08_import( ).
    DATA(ls_result) = lo_import->process_rows( lt_rows ).
    cl_abap_unit_assert=>assert_equals(
      exp = 1 act = lines( ls_result-customers ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 1 act = lines( ls_result-issues ) ).
    DATA(ls_customer) = ls_result-customers[ 1 ].
    cl_abap_unit_assert=>assert_equals(
      exp = lv_length act = strlen( ls_customer-company ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'COMPANY' act = ls_result-issues[ 1 ]-field_name ).
  ENDMETHOD.


  METHOD recover_extra_quote.
    DATA(lv_raw) =
      '"Beispiel GmbH";"Testweg 1";"22000";"Hamburg";"";"040";"1001""'.
    DATA(lt_source) = VALUE zcl_cs08_import=>tt_source( ( import = lv_raw ) ).
    DATA(lo_import) = NEW zcl_cs08_import( ).
    DATA(lt_rows) = lo_import->parse_source( lt_source ).
    cl_abap_unit_assert=>assert_initial( lt_rows[ 1 ]-error_text ).
    cl_abap_unit_assert=>assert_equals(
      exp = lv_raw act = lt_rows[ 1 ]-raw_line ).

    DATA(ls_result) = lo_import->process_rows( lt_rows ).
    cl_abap_unit_assert=>assert_equals(
      exp = 1 act = lines( ls_result-customers ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = '040/1001' act = ls_result-customers[ 1 ]-phone ).
    cl_abap_unit_assert=>assert_equals(
      exp = 1 act = lines( ls_result-issues ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'W' act = ls_result-issues[ 1 ]-severity ).
  ENDMETHOD.


  METHOD reject_other_quote_errors.
    " An unterminated quoted field must still be rejected.
    DATA(lt_source) = VALUE zcl_cs08_import=>tt_source(
      ( import = '"Beispiel GmbH";"Testweg 1";"22000";"Hamburg";"";"040";"1001' ) ).
    DATA(lo_import) = NEW zcl_cs08_import( ).
    DATA(lt_rows) = lo_import->parse_source( lt_source ).
    cl_abap_unit_assert=>assert_not_initial( lt_rows[ 1 ]-error_text ).
    DATA(ls_result) = lo_import->process_rows( lt_rows ).
    cl_abap_unit_assert=>assert_initial( ls_result-customers ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'E' act = ls_result-issues[ 1 ]-severity ).
  ENDMETHOD.


  METHOD log_rows_keep_original.
    DATA lv_run_uuid TYPE zcs08_importlog-run_uuid
      VALUE '00112233445566778899AABBCCDDEEFF'.
    DATA(lv_original) = repeat( val = 'Originalwert;' occ = 150 ).
    DATA(lt_issues) = VALUE zcl_cs08_import=>tt_issues(
      ( source_row = 19 company = 'Beispiel GmbH' field_name = 'CSV'
        severity = 'W' error_text = 'Anfuehrungszeichen bereinigt'
        raw_line = lv_original )
      ( source_row = 180 company = 'Zweite Firma' field_name = 'MEDIUM'
        severity = 'E' error_text = 'Unbekannte Kontaktart'
        raw_line = 'Unveraenderte zweite Originalzeile' ) ).

    DATA(lo_import) = NEW zcl_cs08_import( ).
    DATA(lt_log) = lo_import->build_log_rows(
      it_issues = lt_issues iv_run_uuid = lv_run_uuid ).

    cl_abap_unit_assert=>assert_equals( exp = 2 act = lines( lt_log ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = lv_run_uuid act = lt_log[ 1 ]-run_uuid ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lt_log[ 1 ]-entry_no ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lt_log[ 2 ]-entry_no ).
    cl_abap_unit_assert=>assert_equals( exp = 19 act = lt_log[ 1 ]-source_row ).
    cl_abap_unit_assert=>assert_equals( exp = 'W' act = lt_log[ 1 ]-severity ).
    cl_abap_unit_assert=>assert_equals( exp = 'E' act = lt_log[ 2 ]-severity ).
    cl_abap_unit_assert=>assert_equals( exp = 'O' act = lt_log[ 1 ]-status ).
    cl_abap_unit_assert=>assert_equals(
      exp = lv_original act = lt_log[ 1 ]-raw_line ).
    cl_abap_unit_assert=>assert_not_initial( lt_log[ 1 ]-created_at ).
    cl_abap_unit_assert=>assert_not_initial( lt_log[ 1 ]-created_by ).
  ENDMETHOD.


  METHOD invalid_email_to_memo.
    DATA(lt_rows) = VALUE zcl_cs08_import=>tt_parsed(
      company = 'Beispiel GmbH' street = 'Testweg 1'
      postcode = '22000' city = 'Hamburg'
      ( medium = 'Email' value1 = 'keine-mail' )
      ( medium = 'Email' value1 = 'keine-mail' ) ).

    DATA(lo_import) = NEW zcl_cs08_import( ).
    DATA(ls_result) = lo_import->process_rows( lt_rows ).
    cl_abap_unit_assert=>assert_equals(
      exp = 1 act = lines( ls_result-customers ) ).
    cl_abap_unit_assert=>assert_initial( ls_result-contacts ).
    DATA(ls_customer) = ls_result-customers[ 1 ].
    cl_abap_unit_assert=>assert_initial( ls_customer-email ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'Ungueltige E-Mail: keine-mail' act = ls_customer-memo ).
    cl_abap_unit_assert=>assert_equals(
      exp = 2 act = lines( ls_result-issues ) ).
  ENDMETHOD.

ENDCLASS.

