" Paste into the Test Classes tab of ZCL_CS08_IMPORT.
CLASS ltc_import DEFINITION FINAL FOR TESTING
  DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS email_validation FOR TESTING.
    METHODS merge_contacts FOR TESTING.
    METHODS invalid_email_to_memo FOR TESTING.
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

    DATA(lo_import) = NEW zcl_cs08_import_test_2( ).
    LOOP AT lt_cases INTO DATA(ls_case).
      cl_abap_unit_assert=>assert_equals(
        exp = ls_case-valid
        act = lo_import->is_valid_email( ls_case-email )
        msg = |E-Mail: { ls_case-email }| ).
    ENDLOOP.
  ENDMETHOD.


  METHOD merge_contacts.
    DATA(lt_rows) = VALUE zcl_cs08_import_test_2=>tt_parsed(
      company = 'Beispiel GmbH' street = 'Testweg 1'
      postcode = '22000' city = 'Hamburg'
      ( value1 = '040' value2 = '1001' )
      ( value1 = '040' value2 = '1001' )
      ( value1 = '040' value2 = '1002' )
      ( value1 = '040' value2 = '1003' )
      ( medium = 'Telefax' value1 = '040' value2 = '9000' )
      ( medium = 'Email' value1 = 'erste@example.com' )
      ( medium = 'Email' value1 = 'zweite@example.com' ) ).

    DATA(lo_import) = NEW zcl_cs08_import_test_2( ).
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


  METHOD invalid_email_to_memo.
    DATA(lt_rows) = VALUE zcl_cs08_import_test_2=>tt_parsed(
      company = 'Beispiel GmbH' street = 'Testweg 1'
      postcode = '22000' city = 'Hamburg'
      ( medium = 'Email' value1 = 'keine-mail' )
      ( medium = 'Email' value1 = 'keine-mail' ) ).

    DATA(lo_import) = NEW zcl_cs08_import_test_2( ).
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
*"* use this source file for your ABAP unit test classes

