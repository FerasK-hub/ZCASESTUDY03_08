CLASS zcl_cspm_demo_data DEFINITION
  PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

ENDCLASS.


CLASS zcl_cspm_demo_data IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    CONSTANTS seconds_per_day TYPE i VALUE 86400.

    DATA customers TYPE STANDARD TABLE OF zcspm_customer WITH EMPTY KEY.
    DATA assets    TYPE STANDARD TABLE OF zcspm_asset    WITH EMPTY KEY.
    DATA techs     TYPE STANDARD TABLE OF zcspm_tech     WITH EMPTY KEY.
    DATA faults    TYPE STANDARD TABLE OF zcspm_fault    WITH EMPTY KEY.
    DATA orders    TYPE STANDARD TABLE OF zcspm_order    WITH EMPTY KEY.
    DATA run_at    TYPE timestampl.

    DATA(current_user) = cl_abap_context_info=>get_user_technical_name( ).

    IF current_user IS INITIAL OR strlen( current_user ) > 12.
      out->write( 'Die SAP-Benutzer-ID passt nicht in ZCSPM_TECH-SAP_USER.' ).
      RETURN.
    ENDIF.

    GET TIME STAMP FIELD run_at.

    customers = VALUE #(
      ( customer_id = 'K-0001'
        customer_name = 'Demo Nordwerk GmbH'
        city = 'Bremen' )
      ( customer_id = 'K-0002'
        customer_name = 'Demo Weserpack GmbH'
        city = 'Oldenburg' ) ).

    assets = VALUE #(
      ( asset_id = 'A-0001'
        customer_id = 'K-0001'
        asset_name = 'Hydraulikpresse 01'
        serial_number = 'DEMO-HP-001'
        installation_site = 'Halle 1' )
      ( asset_id = 'A-0002'
        customer_id = 'K-0001'
        asset_name = 'Hydraulikpresse 02'
        serial_number = 'DEMO-HP-002'
        installation_site = 'Halle 2' )
      ( asset_id = 'A-0003'
        customer_id = 'K-0002'
        asset_name = 'Verpackungsanlage 01'
        serial_number = 'DEMO-VA-001'
        installation_site = 'Linie 1' ) ).

    techs = VALUE #(
      ( technician_id = 'T-0001'
        technician_name = 'Mara Petersen'
        sap_user = current_user
        is_active = abap_true )
      ( technician_id = 'T-0002'
        technician_name = 'Jonas Winter'
        is_active = abap_false ) ).

    faults = VALUE #(
      ( fault_type_id = 'F-0001' fault_type_name = 'Druckverlust' )
      ( fault_type_id = 'F-0002' fault_type_name = 'Sensorfehler' ) ).

    TRY.
        " Abgeschlossene Fälle für die Servicehistorie
        orders = VALUE #(
          technician_id = 'T-0001'
          status = 'A'
          priority = '2'
          created_by = current_user
          local_last_changed_by = current_user

          ( order_uuid = '4353504D4445404F8000000000000001'
            asset_id = 'A-0001'
            fault_type_id = 'F-0001'
            short_text = 'Druck fällt im laufenden Betrieb'
            fault_details = 'Der Hydraulikdruck sinkt nach mehreren Presszyklen.'
            cause_text = 'Verschlissene Dichtung am Hydraulikzylinder.'
            measure_text = 'Dichtung ersetzt und Druckhalteprüfung durchgeführt.'
            reported_at = cl_abap_tstmp=>subtractsecs(
              tstmp = run_at
              secs  = 8 * seconds_per_day ) )

          ( order_uuid = '4353504D4445404F8000000000000002'
            asset_id = 'A-0001'
            fault_type_id = 'F-0001'
            short_text = 'Druckaufbau nach Stillstand verzögert'
            fault_details = 'Beim Anfahren wird der Betriebsdruck verspätet erreicht.'
            cause_text = 'Undichte Verschraubung an der Rücklaufleitung.'
            measure_text = 'Verschraubung abgedichtet und Probelauf durchgeführt.'
            reported_at = cl_abap_tstmp=>subtractsecs(
              tstmp = run_at
              secs  = 45 * seconds_per_day ) )

          ( order_uuid = '4353504D4445404F8000000000000003'
            asset_id = 'A-0001'
            fault_type_id = 'F-0002'
            short_text = 'Positionssignal fällt sporadisch aus'
            fault_details = 'Die Steuerung meldet ein fehlendes Positionssignal.'
            cause_text = 'Lose Steckverbindung am Positionssensor.'
            measure_text = 'Steckverbindung gesichert und Sensorsignal geprüft.'
            reported_at = cl_abap_tstmp=>subtractsecs(
              tstmp = run_at
              secs  = 12 * seconds_per_day ) )

          ( order_uuid = '4353504D4445404F8000000000000004'
            asset_id = 'A-0002'
            fault_type_id = 'F-0001'
            short_text = 'Druckschwankung an Presse 02'
            fault_details = 'Der Betriebsdruck schwankt unter Last.'
            cause_text = 'Verschmutzter Hydraulikfilter.'
            measure_text = 'Filter getauscht und Druck unter Last geprüft.'
            reported_at = cl_abap_tstmp=>subtractsecs(
              tstmp = run_at
              secs  = 4 * seconds_per_day ) ) ).

        LOOP AT orders ASSIGNING FIELD-SYMBOL(<order>).
          <order>-assigned_at = cl_abap_tstmp=>add(
            tstmp = <order>-reported_at
            secs  = 1800 ).
          <order>-started_at = cl_abap_tstmp=>add(
            tstmp = <order>-reported_at
            secs  = 3600 ).
          <order>-completed_at = cl_abap_tstmp=>add(
            tstmp = <order>-reported_at
            secs  = 10800 ).
          <order>-local_last_changed_at = <order>-completed_at.
        ENDLOOP.

      CATCH cx_parameter_invalid_range cx_parameter_invalid_type
            INTO DATA(timestamp_error).
        out->write( |Zeitstempel konnten nicht berechnet werden. { timestamp_error->get_text( ) }| ).
        RETURN.
    ENDTRY.

    " Offener Auftrag für den Demoablauf im Serviceleitstand
    APPEND VALUE #(
      order_uuid = '4353504D4445404F8000000000000005'
      asset_id = 'A-0001'
      fault_type_id = 'F-0001'
      short_text = 'Druckverlust erneut gemeldet'
      fault_details = 'Der Kunde meldet erneut einen Druckabfall an Presse 01.'
      status = 'O'
      priority = '3'
      reported_at = run_at
      created_by = current_user
      local_last_changed_by = current_user
      local_last_changed_at = run_at ) TO orders.

    TRY.
        INSERT zcspm_customer FROM TABLE @customers ACCEPTING DUPLICATE KEYS.
        DATA(inserted_customers) = sy-dbcnt.

        INSERT zcspm_asset FROM TABLE @assets ACCEPTING DUPLICATE KEYS.
        DATA(inserted_assets) = sy-dbcnt.

        INSERT zcspm_tech FROM TABLE @techs ACCEPTING DUPLICATE KEYS.
        DATA(inserted_techs) = sy-dbcnt.

        INSERT zcspm_fault FROM TABLE @faults ACCEPTING DUPLICATE KEYS.
        DATA(inserted_faults) = sy-dbcnt.

        INSERT zcspm_order FROM TABLE @orders ACCEPTING DUPLICATE KEYS.
        DATA(inserted_orders) = sy-dbcnt.

        COMMIT WORK.

      CATCH cx_sy_open_sql_db INTO DATA(db_error).
        ROLLBACK WORK.
        out->write( |Ladevorgang zurückgerollt. { db_error->get_text( ) }| ).
        RETURN.
    ENDTRY.

    out->write( |Neu eingefügt in ZCSPM_CUSTOMER – { inserted_customers }| ).
    out->write( |Neu eingefügt in ZCSPM_ASSET    – { inserted_assets }| ).
    out->write( |Neu eingefügt in ZCSPM_TECH     – { inserted_techs }| ).
    out->write( |Neu eingefügt in ZCSPM_FAULT    – { inserted_faults }| ).
    out->write( |Neu eingefügt in ZCSPM_ORDER    – { inserted_orders }| ).
  ENDMETHOD.

ENDCLASS.
