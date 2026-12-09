CLASS zcl_cs08_currency_probe DEFINITION
  PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_cs08_currency_probe IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    DATA lv_amount TYPE p LENGTH 8 DECIMALS 2 VALUE '100.00'.
    DATA lv_source TYPE zcs08_customers-currency VALUE 'EUR'.
    DATA lv_date TYPE d.
    DATA lt_targets TYPE STANDARD TABLE OF zcs08_customers-currency
      WITH EMPTY KEY.

    lv_date = cl_abap_context_info=>get_system_date( ).
    lt_targets = VALUE #( ( 'USD' ) ( 'GBP' ) ( 'CHF' ) ).

    out->write( |Standard-Umrechnungstest: { lv_amount } { lv_source }| ).
    out->write( |Kursdatum: { lv_date DATE = USER }, Kurstyp M| ).
    out->write( 'Nur Lesezugriffe; keine Änderungen und keine Nummernvergabe.' ).

    LOOP AT lt_targets INTO DATA(lv_target).
      TRY.
          " Ohne ON_ERROR wird ein Umrechnungsfehler als Ausnahme gemeldet.
          " So verwechseln wir einen fehlenden Kurs nicht mit einem Betrag 0.
          SELECT SINGLE FROM I_Currency
            FIELDS currency_conversion(
              amount             = @lv_amount,
              source_currency    = Currency,
              target_currency    = @lv_target,
              exchange_rate_date = @lv_date,
              exchange_rate_type = 'M' ) AS ConvertedAmount
            WHERE Currency = @lv_source
            INTO @DATA(lv_result).

          IF sy-subrc <> 0.
            out->write( |Keine Ausgangswährung { lv_source } in I_Currency gefunden.| ).
            RETURN.
          ENDIF.

          out->write( |Erfolg: { lv_amount } { lv_source } = { lv_result } { lv_target }| ).

        CATCH cx_root INTO DATA(lx_error).
          out->write( |{ lv_source } -> { lv_target }: { lx_error->get_text( ) }| ).
      ENDTRY.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.

