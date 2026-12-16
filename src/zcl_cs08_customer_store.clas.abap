CLASS zcl_cs08_customer_store DEFINITION
  PUBLIC
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES tt_customer_rows TYPE STANDARD TABLE OF zcs08_customers WITH EMPTY KEY.
    TYPES tt_contact_rows TYPE STANDARD TABLE OF zcs08_contacts WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_mapping,
        group_no   TYPE i,
        customerid TYPE zcs08_customers-customerid,
      END OF ty_mapping,
      tt_mapping TYPE SORTED TABLE OF ty_mapping WITH UNIQUE KEY group_no,
      BEGIN OF ty_plan,
        new_customers      TYPE tt_customer_rows,
        changed_customers  TYPE tt_customer_rows,
        new_contacts       TYPE tt_contact_rows,
        mapping            TYPE tt_mapping,
        existing_customers TYPE i,
        issues             TYPE zcl_cs08_import=>tt_issues,
      END OF ty_plan.

    " Caller must hold EZCS08_IMP until COMMIT WORK / ROLLBACK WORK.
    " This method never commits and never deletes existing data.
    METHODS save
      IMPORTING is_result      TYPE zcl_cs08_import=>ty_result
      RETURNING VALUE(rs_plan) TYPE ty_plan
      RAISING   zcx_cs08_import.

    " Planning is separate from SQL writes, allowing isolated ABAP Unit tests.
    METHODS build_plan
      IMPORTING is_result      TYPE zcl_cs08_import=>ty_result
                it_customers   TYPE tt_customer_rows
                it_contacts    TYPE tt_contact_rows
      RETURNING VALUE(rs_plan) TYPE ty_plan
      RAISING   zcx_cs08_import.

  PROTECTED SECTION.
    METHODS next_id
      RETURNING VALUE(rv_id) TYPE zcs08_customers-customerid
      RAISING   zcx_cs08_import.

  PRIVATE SECTION.
    TYPES tt_customer_index TYPE SORTED TABLE OF zcs08_customers
      WITH UNIQUE KEY customerid
      WITH NON-UNIQUE SORTED KEY address COMPONENTS
        last_name first_name company street city postcode.
    TYPES tt_contact_index TYPE SORTED TABLE OF zcs08_contacts
      WITH UNIQUE KEY customerid contactid
      WITH NON-UNIQUE SORTED KEY by_value COMPONENTS
        customerid contact_type contact_value.
    TYPES tt_ids TYPE SORTED TABLE OF zcs08_customers-customerid
      WITH UNIQUE KEY table_line.

    METHODS merge_contact
      IMPORTING iv_type TYPE string iv_value TYPE string
      CHANGING cs_customer TYPE zcs08_customers
               ct_contacts TYPE tt_contact_index
               ct_new_contacts TYPE tt_contact_rows
      RAISING zcx_cs08_import.

    METHODS merge_memo
      IMPORTING iv_memo     TYPE string
      CHANGING  cs_customer TYPE zcs08_customers
                ct_issues   TYPE zcl_cs08_import=>tt_issues.

ENDCLASS.


CLASS zcl_cs08_customer_store IMPLEMENTATION.

  METHOD next_id.
    rv_id = zcl_cs08_numbering=>next_customer_id( ).
  ENDMETHOD.


  METHOD build_plan.
    DATA lt_customers TYPE tt_customer_index.
    DATA lt_contacts TYPE tt_contact_index.
    DATA lt_new_ids TYPE tt_ids.
    DATA lt_changed_ids TYPE tt_ids.
    lt_customers = it_customers.
    lt_contacts = it_contacts.

    LOOP AT lt_contacts INTO DATA(ls_old_contact).
      IF NOT line_exists( lt_customers[ customerid = ls_old_contact-customerid ] ).
        RAISE EXCEPTION TYPE zcx_cs08_import
          EXPORTING
            iv_text = |Bestandskontakt ohne Kunden: { ls_old_contact-customerid }|.
      ENDIF.
    ENDLOOP.

    TRY.
        LOOP AT is_result-customers INTO DATA(ls_group).
          IF ls_group-group_no <= 0
             OR line_exists( rs_plan-mapping[ group_no = ls_group-group_no ] ).
            RAISE EXCEPTION TYPE zcx_cs08_import
              EXPORTING
                iv_text = 'Interne Kundenzuordnung ist ungueltig oder doppelt'.
          ENDIF.

          " Lossless conversion also checks the actual DDIC field lengths.
          DATA ls_key TYPE zcs08_customers.
          CLEAR ls_key.
          ls_key-last_name  = EXACT #( ls_group-last_name ).
          ls_key-first_name = EXACT #( ls_group-first_name ).
          ls_key-company    = EXACT #( ls_group-company ).
          ls_key-street     = EXACT #( ls_group-street ).
          ls_key-city       = EXACT #( ls_group-city ).
          ls_key-postcode   = EXACT #( ls_group-postcode ).

          DATA ls_customer TYPE zcs08_customers.
          CLEAR ls_customer.
          DATA(lv_matches) = 0.
          LOOP AT lt_customers INTO DATA(ls_match) USING KEY address
            WHERE last_name = ls_key-last_name
              AND first_name = ls_key-first_name
              AND company = ls_key-company
              AND street = ls_key-street
              AND city = ls_key-city
              AND postcode = ls_key-postcode.
            lv_matches += 1.
            ls_customer = ls_match.
          ENDLOOP.

          IF lv_matches > 1.
            RAISE EXCEPTION TYPE zcx_cs08_import
              EXPORTING
                iv_text = |Mehrere Bestandskunden mit gleicher Adresse: { ls_group-company }|.
          ENDIF.

          IF lv_matches = 0.
            ls_customer = ls_key.
            ls_customer-customerid = next_id( ).
            IF ls_customer-customerid IS INITIAL
               OR line_exists( lt_customers[ customerid = ls_customer-customerid ] ).
              RAISE EXCEPTION TYPE zcx_cs08_import
                EXPORTING
                  iv_text = |Kundennummer ist leer oder bereits belegt: { ls_customer-customerid }|.
            ENDIF.
            INSERT ls_customer-customerid INTO TABLE lt_new_ids.
          ELSE.
            IF ls_customer-customerid IS INITIAL.
              RAISE EXCEPTION TYPE zcx_cs08_import
                EXPORTING
                  iv_text = 'Bestandskunde ohne gueltige Kundennummer gefunden'.
            ENDIF.
            IF NOT line_exists( lt_new_ids[ table_line = ls_customer-customerid ] ).
              rs_plan-existing_customers += 1.
            ENDIF.
          ENDIF.

          DATA(ls_before) = ls_customer.
          merge_contact( EXPORTING iv_type = 'PHONE' iv_value = ls_group-phone
            CHANGING cs_customer = ls_customer ct_contacts = lt_contacts
                     ct_new_contacts = rs_plan-new_contacts ).
          merge_contact( EXPORTING iv_type = 'FAX' iv_value = ls_group-fax
            CHANGING cs_customer = ls_customer ct_contacts = lt_contacts
                     ct_new_contacts = rs_plan-new_contacts ).
          merge_contact( EXPORTING iv_type = 'EMAIL' iv_value = ls_group-email
            CHANGING cs_customer = ls_customer ct_contacts = lt_contacts
                     ct_new_contacts = rs_plan-new_contacts ).
          merge_memo( EXPORTING iv_memo = ls_group-memo
            CHANGING cs_customer = ls_customer ct_issues = rs_plan-issues ).

          IF line_exists( lt_new_ids[ table_line = ls_customer-customerid ] ).
            ls_customer-last_date = cl_abap_context_info=>get_system_date( ).
          ELSEIF ls_before-phone <> ls_customer-phone
              OR ls_before-fax <> ls_customer-fax
              OR ls_before-email <> ls_customer-email
              OR ls_before-memo <> ls_customer-memo.
            ls_customer-last_date = cl_abap_context_info=>get_system_date( ).
            INSERT ls_customer-customerid INTO TABLE lt_changed_ids.
          ENDIF.

          MODIFY TABLE lt_customers FROM ls_customer.
          IF sy-subrc <> 0.
            INSERT ls_customer INTO TABLE lt_customers.
          ENDIF.
          INSERT VALUE #( group_no = ls_group-group_no
                          customerid = ls_customer-customerid ) INTO TABLE rs_plan-mapping.
        ENDLOOP.

        LOOP AT is_result-contacts INTO DATA(ls_extra).
          READ TABLE rs_plan-mapping INTO DATA(ls_mapping)
            WITH TABLE KEY group_no = ls_extra-group_no.
          IF sy-subrc <> 0.
            RAISE EXCEPTION TYPE zcx_cs08_import
              EXPORTING
                iv_text = |Zusatzkontakt ohne Kundenzuordnung: Gruppe { ls_extra-group_no }|.
          ENDIF.

          ls_customer = lt_customers[ customerid = ls_mapping-customerid ].
          ls_before = ls_customer.
          merge_contact( EXPORTING iv_type = ls_extra-contact_type
                                  iv_value = ls_extra-contact_value
            CHANGING cs_customer = ls_customer ct_contacts = lt_contacts
                     ct_new_contacts = rs_plan-new_contacts ).

          IF ls_before-phone <> ls_customer-phone OR ls_before-fax <> ls_customer-fax
             OR ls_before-email <> ls_customer-email.
            ls_customer-last_date = cl_abap_context_info=>get_system_date( ).
            IF NOT line_exists( lt_new_ids[ table_line = ls_customer-customerid ] ).
              INSERT ls_customer-customerid INTO TABLE lt_changed_ids.
            ENDIF.
            MODIFY TABLE lt_customers FROM ls_customer.
          ENDIF.
        ENDLOOP.

        LOOP AT lt_new_ids INTO DATA(lv_new_id).
          APPEND lt_customers[ customerid = lv_new_id ] TO rs_plan-new_customers.
        ENDLOOP.
        LOOP AT lt_changed_ids INTO DATA(lv_changed_id).
          APPEND lt_customers[ customerid = lv_changed_id ] TO rs_plan-changed_customers.
        ENDLOOP.
      CATCH zcx_cs08_import INTO DATA(lx_known).
        RAISE EXCEPTION lx_known.
      CATCH cx_root INTO DATA(lx_plan).
        RAISE EXCEPTION TYPE zcx_cs08_import
          EXPORTING
            iv_text  = |Speicherplanung fehlgeschlagen: { lx_plan->get_text( ) }|
            previous = lx_plan.
    ENDTRY.
  ENDMETHOD.


  METHOD merge_contact.
    IF iv_value IS INITIAL.
      RETURN.
    ENDIF.

    DATA(lv_main) = SWITCH string( iv_type
      WHEN 'PHONE' THEN cs_customer-phone
      WHEN 'FAX' THEN cs_customer-fax
      WHEN 'EMAIL' THEN cs_customer-email ).
    IF iv_type <> 'PHONE' AND iv_type <> 'FAX' AND iv_type <> 'EMAIL'.
      RAISE EXCEPTION TYPE zcx_cs08_import
        EXPORTING
          iv_text = |Ungueltige Kontaktart vor Speicherung: { iv_type }|.
    ENDIF.
    IF lv_main = iv_value.
      RETURN.
    ENDIF.

    DATA ls_contact TYPE zcs08_contacts.
    ls_contact-customerid = cs_customer-customerid.
    ls_contact-contact_type = EXACT #( iv_type ).
    ls_contact-contact_value = EXACT #( iv_value ).

    READ TABLE ct_contacts TRANSPORTING NO FIELDS
      WITH TABLE KEY by_value COMPONENTS
        customerid = ls_contact-customerid
        contact_type = ls_contact-contact_type
        contact_value = ls_contact-contact_value.
    IF sy-subrc = 0.
      RETURN.
    ENDIF.

    DATA(lv_limit) = COND i( WHEN iv_type = 'EMAIL' THEN 60 ELSE 15 ).
    IF lv_main IS INITIAL AND strlen( iv_value ) <= lv_limit.
      CASE iv_type.
        WHEN 'PHONE'. cs_customer-phone = EXACT #( iv_value ).
        WHEN 'FAX'. cs_customer-fax = EXACT #( iv_value ).
        WHEN 'EMAIL'. cs_customer-email = EXACT #( iv_value ).
      ENDCASE.
      RETURN.
    ENDIF.

    DATA(lv_max) = 0.
    LOOP AT ct_contacts INTO DATA(ls_existing)
      WHERE customerid = cs_customer-customerid.
      DATA(lv_contact_no) = CONV i( ls_existing-contactid ).
      IF lv_contact_no > lv_max.
        lv_max = lv_contact_no.
      ENDIF.
    ENDLOOP.
    IF lv_max >= 999999.
      RAISE EXCEPTION TYPE zcx_cs08_import
        EXPORTING
          iv_text = |Kontakt-IDs ausgeschoepft fuer Kunde { cs_customer-customerid }|.
    ENDIF.

    ls_contact-contactid = lv_max + 1.
    INSERT ls_contact INTO TABLE ct_contacts.
    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_cs08_import
        EXPORTING
          iv_text = 'Kontakt-ID ist bereits belegt'.
    ENDIF.
    APPEND ls_contact TO ct_new_contacts.
  ENDMETHOD.


  METHOD merge_memo.
    IF iv_memo IS INITIAL.
      RETURN.
    ENDIF.
    DATA(lv_current) = CONV string( cs_customer-memo ).
    DATA(lv_padded_current) = |; { lv_current }; |.
    DATA(lv_padded_incoming) = |; { iv_memo }; |.
    IF contains( val = lv_padded_current sub = lv_padded_incoming ).
      RETURN.
    ENDIF.

    DATA(lv_merged) = COND string(
      WHEN lv_current IS INITIAL THEN iv_memo
      ELSE |{ lv_current }; { iv_memo }| ).
    IF strlen( lv_merged ) <= 255.
      cs_customer-memo = EXACT #( lv_merged ).
    ELSE.
      MESSAGE i018(zcs08_implog) WITH cs_customer-customerid INTO DATA(lv_memo_error).
      APPEND VALUE #( company = cs_customer-company field_name = 'MEMO'
        severity = 'E'
        error_text = lv_memo_error
        ) TO ct_issues.
    ENDIF.
  ENDMETHOD.


  METHOD save.
    TRY.
        SELECT FROM zcs08_customers FIELDS * INTO TABLE @DATA(lt_customers).
        SELECT FROM zcs08_contacts FIELDS * INTO TABLE @DATA(lt_contacts).

        rs_plan = build_plan( is_result = is_result
          it_customers = lt_customers it_contacts = lt_contacts ).

        IF rs_plan-new_customers IS NOT INITIAL.
          INSERT zcs08_customers FROM TABLE @rs_plan-new_customers.
          IF sy-subrc <> 0 OR sy-dbcnt <> lines( rs_plan-new_customers ).
            RAISE EXCEPTION TYPE zcx_cs08_import
              EXPORTING
                iv_text = 'Neue Kunden wurden nicht vollstaendig eingefuegt'.
          ENDIF.
        ENDIF.

        LOOP AT rs_plan-changed_customers INTO DATA(ls_changed).
          UPDATE zcs08_customers
            SET phone = @ls_changed-phone, fax = @ls_changed-fax,
                email = @ls_changed-email, memo = @ls_changed-memo,
                last_date = @ls_changed-last_date
            WHERE customerid = @ls_changed-customerid.
          IF sy-subrc <> 0 OR sy-dbcnt <> 1.
            RAISE EXCEPTION TYPE zcx_cs08_import
              EXPORTING
                iv_text = |Kunde konnte nicht aktualisiert werden: { ls_changed-customerid }|.
          ENDIF.
        ENDLOOP.

        IF rs_plan-new_contacts IS NOT INITIAL.
          INSERT zcs08_contacts FROM TABLE @rs_plan-new_contacts.
          IF sy-subrc <> 0 OR sy-dbcnt <> lines( rs_plan-new_contacts ).
            RAISE EXCEPTION TYPE zcx_cs08_import
              EXPORTING
                iv_text = 'Zusatzkontakte wurden nicht vollstaendig eingefuegt'.
          ENDIF.
        ENDIF.
      CATCH zcx_cs08_import INTO DATA(lx_known).
        RAISE EXCEPTION lx_known.
      CATCH cx_root INTO DATA(lx_db).
        RAISE EXCEPTION TYPE zcx_cs08_import
          EXPORTING
            iv_text  = |Datenuebernahme fehlgeschlagen: { lx_db->get_text( ) }|
            previous = lx_db.
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

