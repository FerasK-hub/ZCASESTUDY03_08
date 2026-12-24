*"* use this source file for your ABAP unit test classes
CLASS ltc_flight_buffer DEFINITION FINAL
  FOR TESTING DURATION SHORT RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    CLASS-DATA environment TYPE REF TO if_osql_test_environment.
    DATA buffer TYPE REF TO zcl_s4d401_flight_buffer.
    DATA fixture TYPE STANDARD TABLE OF zs4d401_req WITH DEFAULT KEY.

    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS replace_fixture.
    METHODS c01_keeps_loaded_carriers  FOR TESTING.
    METHODS c02_caches_empty_scope    FOR TESTING.
    METHODS c03_refresh_is_unique     FOR TESTING.
    METHODS c04_refresh_changed_data  FOR TESTING.
    METHODS c05_full_key_and_group    FOR TESTING.
    METHODS c06_local_status          FOR TESTING.
    METHODS c07_table_variants        FOR TESTING.
    METHODS c08_currency_context      FOR TESTING.
    METHODS filter_and_reduce         FOR TESTING.
    METHODS destination_after_reload  FOR TESTING.
ENDCLASS.

CLASS ltc_flight_buffer IMPLEMENTATION.
  METHOD class_setup.
    environment = cl_osql_test_environment=>create(
      i_dependency_list = VALUE #( ( 'ZS4D401_REQ' ) ) ).
  ENDMETHOD.

  METHOD class_teardown.
    environment->destroy( ).
  ENDMETHOD.

  METHOD setup.
    buffer = NEW #( ).
    DATA(departure) = CONV utclong( '2025-03-01 08:00:00' ).
    DATA(arrival) = CONV utclong( '2025-03-01 10:00:00' ).
    fixture = VALUE #(
      client = sy-mandt airport_from = 'HAM' departure_utc = departure arrival_utc = arrival
      ( request_id = 'R-000001' carrier_id = 'LH' airport_to = 'BER'
        service_level = 'EXPRESS' quantity = 2 unit_price = 10 currency = 'EUR' )
      ( request_id = 'R-000002' carrier_id = 'LH' airport_to = 'FRA'
        service_level = 'STANDARD' quantity = 3 unit_price = 10 currency = 'USD' )
      ( request_id = 'R-000003' carrier_id = 'SQ' airport_to = 'BER'
        service_level = 'EXPRESS' quantity = 5 unit_price = 10 currency = 'EUR' ) ).
    replace_fixture( ).
  ENDMETHOD.

  METHOD replace_fixture.
    environment->clear_doubles( ).
    environment->insert_test_data( i_data = fixture ).
  ENDMETHOD.

  METHOD c01_keeps_loaded_carriers.
    DATA(first_lh) = buffer->get_by_carrier( 'LH' ).
    DATA(sq) = buffer->get_by_carrier( 'SQ' ).
    DATA(second_lh) = buffer->get_by_carrier( 'LH' ).
    cl_abap_unit_assert=>assert_equals( act = lines( first_lh ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = lines( sq ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = second_lh exp = first_lh ).
    cl_abap_unit_assert=>assert_equals( act = buffer->raw_read_count exp = 2 ).
  ENDMETHOD.

  METHOD c02_caches_empty_scope.
    cl_abap_unit_assert=>assert_initial( buffer->get_by_carrier( 'QQQ' ) ).
    cl_abap_unit_assert=>assert_initial( buffer->get_by_carrier( 'QQQ' ) ).
    cl_abap_unit_assert=>assert_equals( act = buffer->raw_read_count exp = 1 ).
  ENDMETHOD.

  METHOD c03_refresh_is_unique.
    DATA(sq) = buffer->get_by_carrier( 'SQ' ).
    buffer->refresh_carrier( 'LH' ).
    buffer->refresh_carrier( 'LH' ).
    DATA(lh) = buffer->get_by_carrier( 'LH' ).
    cl_abap_unit_assert=>assert_equals( act = lines( lh ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = lh[ 1 ]-request_id exp = 'R-000001' ).
    cl_abap_unit_assert=>assert_equals( act = lh[ 2 ]-request_id exp = 'R-000002' ).
    cl_abap_unit_assert=>assert_equals( act = buffer->get_by_carrier( 'SQ' ) exp = sq ).
    cl_abap_unit_assert=>assert_equals( act = buffer->raw_read_count exp = 3 ).
  ENDMETHOD.

  METHOD c04_refresh_changed_data.
    cl_abap_unit_assert=>assert_equals( act = buffer->set_reviewed_for_carrier( 'LH' ) exp = 2 ).
    fixture[ request_id = 'R-000001' ]-quantity = 9.
    DELETE fixture WHERE request_id = 'R-000002'.
    replace_fixture( ).

    DATA(stale) = buffer->find_loaded( 'R-000001' ).
    cl_abap_unit_assert=>assert_equals( act = stale-quantity
      exp = CONV zs4d401_req-quantity( 2 ) ).
    buffer->refresh_carrier( 'LH' ).
    DATA(fresh) = buffer->find_loaded( 'R-000001' ).
    cl_abap_unit_assert=>assert_equals( act = fresh-quantity
      exp = CONV zs4d401_req-quantity( 9 ) ).
    cl_abap_unit_assert=>assert_equals( act = fresh-reviewed exp = abap_true ).
    cl_abap_unit_assert=>assert_initial( buffer->find_loaded( 'R-000002' ) ).
    cl_abap_unit_assert=>assert_equals( act = buffer->raw_read_count exp = 2 ).
  ENDMETHOD.

  METHOD c05_full_key_and_group.
    DATA(carrier_rows) = buffer->get_by_carrier( 'LH' ).
    cl_abap_unit_assert=>assert_equals( act = buffer->find_loaded( 'R-000001' )
      exp = carrier_rows[ request_id = 'R-000001' ] ).
    cl_abap_unit_assert=>assert_initial( buffer->find_loaded( 'R-999999' ) ).
    cl_abap_unit_assert=>assert_equals( act = buffer->raw_read_count exp = 1 ).
  ENDMETHOD.

  METHOD c06_local_status.
    DATA(sq_before) = buffer->get_by_carrier( 'SQ' ).
    cl_abap_unit_assert=>assert_equals( act = buffer->set_reviewed_for_carrier( 'LH' ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = buffer->set_reviewed_for_carrier( 'LH' ) exp = 0 ).
    DATA(lh) = buffer->get_by_carrier( 'LH' ).
    LOOP AT lh INTO DATA(row).
      cl_abap_unit_assert=>assert_equals( act = row-reviewed exp = abap_true ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( act = buffer->get_by_carrier( 'SQ' ) exp = sq_before ).
    cl_abap_unit_assert=>assert_equals( act = buffer->raw_read_count exp = 2 ).
  ENDMETHOD.

  METHOD c07_table_variants.
  CONSTANTS carrier TYPE zcl_s4d401_flight_buffer=>ty_carrier VALUE 'LH'.
    DATA(standard) = buffer->get_by_carrier( 'LH' ).
    DATA(sq) = buffer->get_by_carrier( 'SQ' ).
    APPEND LINES OF sq TO standard.
    DATA sorted TYPE SORTED TABLE OF zcl_s4d401_flight_buffer=>ty_row WITH UNIQUE KEY request_id.
    DATA indexed TYPE zcl_s4d401_flight_buffer=>ty_indexed_rows.
    sorted = standard.
    indexed = standard.

    cl_abap_unit_assert=>assert_equals( act = sorted[ request_id = 'R-000001' ]
      exp = standard[ request_id = 'R-000001' ] ).
    cl_abap_unit_assert=>assert_equals( act = indexed[ request_id = 'R-000001' ]
      exp = standard[ request_id = 'R-000001' ] ).
    DATA(standard_group) = VALUE zcl_s4d401_flight_buffer=>ty_rows(
      FOR row IN standard WHERE ( carrier_id = 'LH' ) ( row ) ).
    DATA(sorted_group) = VALUE zcl_s4d401_flight_buffer=>ty_rows(
      FOR row IN sorted WHERE ( carrier_id = 'LH' ) ( row ) ).
  DATA(indexed_group) = FILTER zcl_s4d401_flight_buffer=>ty_rows(
  indexed USING KEY by_carrier WHERE carrier_id = carrier ).
    cl_abap_unit_assert=>assert_equals( act = sorted_group exp = standard_group ).
    cl_abap_unit_assert=>assert_equals( act = indexed_group exp = standard_group ).
  ENDMETHOD.

  METHOD c08_currency_context.
    DATA(old_eur) = buffer->value_by_carrier(
      iv_carrier = 'LH' iv_target_currency = 'EUR'
      iv_rate_date = zcl_s4d401_flight_sql=>missing_rate_date
      iv_rate_type = zcl_s4d401_flight_sql=>missing_rate_type ).
    DATA(new_eur) = buffer->value_by_carrier(
      iv_carrier = 'LH' iv_target_currency = 'EUR'
      iv_rate_date = zcl_s4d401_flight_sql=>demo_rate_date
      iv_rate_type = zcl_s4d401_flight_sql=>demo_rate_type ).
    DATA(new_usd) = buffer->value_by_carrier(
      iv_carrier = 'LH' iv_target_currency = 'USD'
      iv_rate_date = zcl_s4d401_flight_sql=>demo_rate_date
      iv_rate_type = zcl_s4d401_flight_sql=>demo_rate_type ).

    cl_abap_unit_assert=>assert_equals( act = old_eur[ request_id = 'R-000002' ]-fx_status
      exp = 'NO_RATE' msg = 'Prüfe den bewusst fehlenden USD-EUR-Kurs aus Aufgabe 2.' ).
    cl_abap_unit_assert=>assert_equals( act = new_eur[ request_id = 'R-000002' ]-fx_status
      exp = 'OK' msg = 'Prüfe einen verwendbaren USD-EUR-Kurs aus Aufgabe 2.' ).
    cl_abap_unit_assert=>assert_equals( act = new_eur[ request_id = 'R-000002' ]-rate_date
      exp = zcl_s4d401_flight_sql=>demo_rate_date ).
    DATA(usd) = new_usd[ request_id = 'R-000002' ].
    cl_abap_unit_assert=>assert_equals( act = usd-target_currency exp = 'USD' ).
    cl_abap_unit_assert=>assert_equals( act = usd-target_amount
      exp = CONV zcl_s4d401_flight_buffer=>ty_money( 30 ) ).
    cl_abap_unit_assert=>assert_equals( act = usd-fx_status exp = 'OK' ).
    cl_abap_unit_assert=>assert_equals( act = buffer->raw_read_count exp = 1 ).
  ENDMETHOD.

  METHOD filter_and_reduce.
    DATA(lh) = buffer->get_by_carrier( 'LH' ).
    DATA reference TYPE zcl_s4d401_flight_buffer=>ty_rows.
    DATA reference_total TYPE decfloat34.
    LOOP AT lh INTO DATA(row) WHERE service_level = 'EXPRESS'.
      APPEND row TO reference.
      reference_total += row-quantity.
    ENDLOOP.

    DATA(filtered) = zcl_s4d401_flight_buffer=>filter_service(
      it_rows = lh iv_service = 'EXPRESS' ).
    cl_abap_unit_assert=>assert_equals( act = filtered exp = reference ).
    cl_abap_unit_assert=>assert_equals( act = lines( filtered ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_s4d401_flight_buffer=>total_quantity( filtered ) exp = reference_total ).
  ENDMETHOD.

  METHOD destination_after_reload.
    cl_abap_unit_assert=>assert_equals( act = buffer->set_reviewed_for_carrier( 'LH' ) exp = 2 ).
    DATA(berlin) = buffer->get_by_destination( 'BER' ).
    cl_abap_unit_assert=>assert_equals( act = lines( berlin ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = berlin[ 1 ]-request_id exp = 'R-000001' ).
    cl_abap_unit_assert=>assert_equals( act = berlin[ 1 ]-reviewed exp = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = berlin[ 2 ]-request_id exp = 'R-000003' ).
    cl_abap_unit_assert=>assert_equals( act = buffer->raw_read_count exp = 2 ).

    fixture[ request_id = 'R-000001' ]-airport_to = 'MUC'.
    replace_fixture( ).
    buffer->refresh_carrier( 'LH' ).
    berlin = buffer->get_by_destination( 'BER' ).
    DATA(munich) = buffer->get_by_destination( 'MUC' ).
    cl_abap_unit_assert=>assert_equals( act = lines( berlin ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = berlin[ 1 ]-carrier_id exp = 'SQ' ).
    cl_abap_unit_assert=>assert_equals( act = munich[ 1 ]-request_id exp = 'R-000001' ).
    cl_abap_unit_assert=>assert_equals( act = munich[ 1 ]-reviewed exp = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = buffer->raw_read_count exp = 3 ).
  ENDMETHOD.
ENDCLASS.

