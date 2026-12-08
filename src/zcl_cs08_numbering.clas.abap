CLASS zcl_cs08_numbering DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    CONSTANTS number_range_object
      TYPE cl_numberrange_intervals=>nr_object VALUE 'ZCS08_CUST'.
    CONSTANTS interval_number
      TYPE cl_numberrange_intervals=>nr_interval_int VALUE '01'.

    CLASS-METHODS ensure_interval
      RAISING zcx_cs08_import.

    CLASS-METHODS next_customer_id
      RETURNING VALUE(rv_customerid) TYPE zcs08_customers-customerid
      RAISING zcx_cs08_import.

ENDCLASS.


CLASS zcl_cs08_numbering IMPLEMENTATION.

  METHOD ensure_interval.
    TRY.
        cl_numberrange_intervals=>read(
          EXPORTING object = number_range_object
          IMPORTING interval = DATA(lt_existing) ).

        READ TABLE lt_existing INTO DATA(ls_existing)
          WITH KEY nrrangenr = interval_number.

        IF sy-subrc = 0.
          IF ls_existing-externind IS NOT INITIAL
             OR ls_existing-subobject IS NOT INITIAL
             OR ls_existing-toyear IS NOT INITIAL.
            RAISE EXCEPTION TYPE zcx_cs08_import
              EXPORTING iv_text = 'Intervall 01 muss intern, ohne Unterobjekt und ohne Geschaeftsjahr sein'.
          ENDIF.

          DATA(lv_from) = CONV int8( ls_existing-fromnumber ).
          DATA(lv_to) = CONV int8( ls_existing-tonumber ).
          IF lv_from <> 1 OR lv_to <> 999999.
            RAISE EXCEPTION TYPE zcx_cs08_import
              EXPORTING iv_text = 'Intervall 01 ist vorhanden, aber nicht mit 000001 bis 999999; es wurde nichts geaendert'.
          ENDIF.

          " Never update NRLEVEL or recreate an existing interval.
          RETURN.
        ENDIF.

        cl_numberrange_intervals=>create(
          EXPORTING
            object = number_range_object
            interval = VALUE #(
              ( nrrangenr = interval_number fromnumber = '000001'
                tonumber = '999999' procind = 'I' ) )
          IMPORTING
            error = DATA(lv_error)
            error_inf = DATA(ls_error)
            error_iv = DATA(lt_errors)
            warning = DATA(lv_warning) ).

        IF lv_error = abap_true.
          RAISE EXCEPTION TYPE zcx_cs08_import
            EXPORTING iv_text = |Intervall konnte nicht angelegt werden; NR-Meldung { ls_error-msgnr }|.
        ENDIF.
      CATCH zcx_cs08_import INTO DATA(lx_known).
        RAISE EXCEPTION lx_known.
      CATCH cx_root INTO DATA(lx_error).
        RAISE EXCEPTION TYPE zcx_cs08_import
          EXPORTING iv_text = |Nummernkreis-Einrichtung: { lx_error->get_text( ) }. Objekt ZCS08_CUST vorher in ADT anlegen und aktivieren.|
                    previous = lx_error.
    ENDTRY.
  ENDMETHOD.


  METHOD next_customer_id.
    DATA lv_numeric TYPE int8.

    TRY.
        cl_numberrange_runtime=>number_get(
          EXPORTING
            object = number_range_object
            nr_range_nr = interval_number
            quantity = 1
          IMPORTING
            number = DATA(lv_number)
            returncode = DATA(lv_returncode)
            returned_quantity = DATA(lv_quantity) ).

        lv_numeric = CONV int8( lv_number ).
      CATCH cx_root INTO DATA(lx_error).
        RAISE EXCEPTION TYPE zcx_cs08_import
          EXPORTING iv_text = |Kundennummer konnte nicht vergeben werden: { lx_error->get_text( ) }|
                    previous = lx_error.
    ENDTRY.

    IF lv_quantity <> 1 OR lv_numeric < 1 OR lv_numeric > 999999.
      RAISE EXCEPTION TYPE zcx_cs08_import
        EXPORTING iv_text = 'Nummernkreis liefert keine einzelne gueltige sechsstellige Kundennummer'.
    ENDIF.

    " Return codes 1 (warning threshold) and 2 (last number) still
    " return a usable number. Do not silently accept other codes.
    IF lv_returncode IS NOT INITIAL AND lv_returncode <> '0'
       AND lv_returncode <> '1' AND lv_returncode <> '2'.
      RAISE EXCEPTION TYPE zcx_cs08_import
        EXPORTING iv_text = |Unerwarteter Nummernkreis-Rueckgabewert: { lv_returncode }|.
    ENDIF.

    DATA lv_numc TYPE n LENGTH 6.
    lv_numc = lv_numeric.
    rv_customerid = lv_numc.
  ENDMETHOD.

ENDCLASS.

