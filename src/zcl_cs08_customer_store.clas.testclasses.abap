" Paste into the Test Classes tab of ZCL_CS08_CUSTOMER_STORE.
" These tests perform no SQL writes and consume no number-range numbers.
CLASS lcl_store_fake DEFINITION INHERITING FROM zcl_cs08_customer_store.
  PUBLIC SECTION.
    DATA number_calls TYPE i READ-ONLY.
  PROTECTED SECTION.
    METHODS next_id REDEFINITION.
ENDCLASS.

CLASS lcl_store_fake IMPLEMENTATION.
  METHOD next_id.
    number_calls += 1.
    DATA lv_numc TYPE n LENGTH 6.
    lv_numc = number_calls.
    rv_id = lv_numc.
  ENDMETHOD.
ENDCLASS.

CLASS ltc_store DEFINITION FINAL FOR TESTING
  DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    METHODS first_and_repeat FOR TESTING RAISING cx_static_check.
    METHODS preserve_primary FOR TESTING RAISING cx_static_check.
    METHODS new_contact_once FOR TESTING RAISING cx_static_check.
    METHODS map_actual_ids FOR TESTING RAISING cx_static_check.
    METHODS reject_ambiguous_address FOR TESTING RAISING cx_static_check.
ENDCLASS.

CLASS ltc_store IMPLEMENTATION.
  METHOD first_and_repeat.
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
    DATA(ls_input) = lo_import->process_rows( lt_rows ).
    DATA(lo_first) = NEW lcl_store_fake( ).
    DATA(ls_first) = lo_first->build_plan(
      is_result = ls_input it_customers = VALUE #( ) it_contacts = VALUE #( ) ).

    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( ls_first-new_customers ) ).
    cl_abap_unit_assert=>assert_equals( exp = 3 act = lines( ls_first-new_contacts ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lo_first->number_calls ).
    cl_abap_unit_assert=>assert_equals(
      exp = '000001' act = ls_first-new_customers[ 1 ]-customerid ).
    LOOP AT ls_first-new_contacts INTO DATA(ls_contact).
      cl_abap_unit_assert=>assert_equals( exp = '000001' act = ls_contact-customerid ).
    ENDLOOP.

    DATA(lo_repeat) = NEW lcl_store_fake( ).
    DATA(ls_repeat) = lo_repeat->build_plan( is_result = ls_input
      it_customers = ls_first-new_customers it_contacts = ls_first-new_contacts ).
    cl_abap_unit_assert=>assert_initial( ls_repeat-new_customers ).
    cl_abap_unit_assert=>assert_initial( ls_repeat-changed_customers ).
    cl_abap_unit_assert=>assert_initial( ls_repeat-new_contacts ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = ls_repeat-existing_customers ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = lo_repeat->number_calls ).
  ENDMETHOD.

  METHOD preserve_primary.
    DATA(ls_input) = VALUE zcl_cs08_import=>ty_result(
      customers = VALUE #( ( group_no = 1 company = 'Firma A'
        street = 'Weg 1' city = 'Bremen' postcode = '28195' phone = '0421/222' ) ) ).
    DATA(lt_existing) = VALUE zcl_cs08_customer_store=>tt_customer_rows(
      ( customerid = '000123' company = 'Firma A' street = 'Weg 1'
        city = 'Bremen' postcode = '28195' phone = '0421/111' memo = 'Bestehende Notiz' ) ).
    DATA(lo_store) = NEW lcl_store_fake( ).
    DATA(ls_plan) = lo_store->build_plan( is_result = ls_input
      it_customers = lt_existing it_contacts = VALUE #( ) ).
    cl_abap_unit_assert=>assert_initial( ls_plan-new_customers ).
    cl_abap_unit_assert=>assert_initial( ls_plan-changed_customers ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( ls_plan-new_contacts ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = '000123' act = ls_plan-new_contacts[ 1 ]-customerid ).
    cl_abap_unit_assert=>assert_equals(
      exp = '0421/222' act = ls_plan-new_contacts[ 1 ]-contact_value ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = lo_store->number_calls ).
  ENDMETHOD.

  METHOD new_contact_once.
    DATA(ls_input) = VALUE zcl_cs08_import=>ty_result(
      customers = VALUE #( ( group_no = 1 company = 'Firma A'
        street = 'Weg 1' city = 'Bremen' postcode = '28195' phone = '0421/111' ) )
      contacts = VALUE #( ( group_no = 1 contact_type = 'PHONE'
        contact_value = '0421/333' ) ) ).
    DATA(lt_customers) = VALUE zcl_cs08_customer_store=>tt_customer_rows(
      ( customerid = '000123' company = 'Firma A' street = 'Weg 1'
        city = 'Bremen' postcode = '28195' phone = '0421/111' ) ).
    DATA(lt_contacts) = VALUE zcl_cs08_customer_store=>tt_contact_rows(
      ( customerid = '000123' contactid = '000007'
        contact_type = 'PHONE' contact_value = '0421/222' ) ).
    DATA(lo_store) = NEW lcl_store_fake( ).
    DATA(ls_first) = lo_store->build_plan( is_result = ls_input
      it_customers = lt_customers it_contacts = lt_contacts ).

    cl_abap_unit_assert=>assert_initial( ls_first-new_customers ).
    cl_abap_unit_assert=>assert_initial( ls_first-changed_customers ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = ls_first-existing_customers ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = lines( ls_first-new_contacts ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = '000123' act = ls_first-new_contacts[ 1 ]-customerid ).
    cl_abap_unit_assert=>assert_equals(
      exp = '000008' act = ls_first-new_contacts[ 1 ]-contactid ).
    cl_abap_unit_assert=>assert_equals(
      exp = 'PHONE' act = ls_first-new_contacts[ 1 ]-contact_type ).
    cl_abap_unit_assert=>assert_equals(
      exp = '0421/333' act = ls_first-new_contacts[ 1 ]-contact_value ).

    " Simulate the saved contact as existing data for the next run.
    APPEND LINES OF ls_first-new_contacts TO lt_contacts.
    DATA(ls_repeat) = lo_store->build_plan( is_result = ls_input
      it_customers = lt_customers it_contacts = lt_contacts ).
    cl_abap_unit_assert=>assert_initial( ls_repeat-new_customers ).
    cl_abap_unit_assert=>assert_initial( ls_repeat-changed_customers ).
    cl_abap_unit_assert=>assert_initial( ls_repeat-new_contacts ).
    cl_abap_unit_assert=>assert_equals( exp = 1 act = ls_repeat-existing_customers ).
    cl_abap_unit_assert=>assert_equals( exp = 0 act = lo_store->number_calls ).
  ENDMETHOD.

  METHOD map_actual_ids.
    DATA(ls_input) = VALUE zcl_cs08_import=>ty_result(
      customers = VALUE #(
        ( group_no = 10 company = 'Firma A' phone = '111' )
        ( group_no = 20 company = 'Firma B' phone = '222' ) )
      contacts = VALUE #( ( group_no = 20 contact_type = 'PHONE' contact_value = '333' ) ) ).
    DATA(lo_store) = NEW lcl_store_fake( ).
    DATA(ls_plan) = lo_store->build_plan( is_result = ls_input
      it_customers = VALUE #( ) it_contacts = VALUE #( ) ).
    cl_abap_unit_assert=>assert_equals(
      exp = '000002' act = ls_plan-mapping[ group_no = 20 ]-customerid ).
    cl_abap_unit_assert=>assert_equals(
      exp = '000002' act = ls_plan-new_contacts[ 1 ]-customerid ).
    cl_abap_unit_assert=>assert_equals( exp = 2 act = lo_store->number_calls ).
  ENDMETHOD.

  METHOD reject_ambiguous_address.
    DATA(ls_input) = VALUE zcl_cs08_import=>ty_result(
      customers = VALUE #( ( group_no = 1 company = 'Firma A' ) ) ).
    DATA(lt_existing) = VALUE zcl_cs08_customer_store=>tt_customer_rows(
      ( customerid = '000123' company = 'Firma A' )
      ( customerid = '000124' company = 'Firma A' ) ).
    DATA(lo_store) = NEW lcl_store_fake( ).
    TRY.
        DATA(ls_plan) = lo_store->build_plan( is_result = ls_input
          it_customers = lt_existing it_contacts = VALUE #( ) ).
        cl_abap_unit_assert=>fail( 'Mehrdeutige Adresse wurde akzeptiert' ).
      CATCH zcx_cs08_import INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_not_initial( lx_error->error_text ).
    ENDTRY.
    cl_abap_unit_assert=>assert_equals( exp = 0 act = lo_store->number_calls ).
  ENDMETHOD.
ENDCLASS.

