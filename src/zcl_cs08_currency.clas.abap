CLASS zcl_cs08_currency DEFINITION
  PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_result,
        ok         TYPE abap_bool,
        amount     TYPE zcs08_customers-sales_volume_target,
        rate_date  TYPE zcs08_customers-change_rate_date,
        error_text TYPE string,
      END OF ty_result.

    CLASS-METHODS convert
      IMPORTING
                iv_amount        TYPE zcs08_customers-sales_volume
                iv_source        TYPE zcs08_customers-currency
                iv_target        TYPE zcs08_customers-currency_target
                iv_date          TYPE zcs08_customers-change_rate_date OPTIONAL
      RETURNING VALUE(rs_result) TYPE ty_result.
ENDCLASS.

CLASS zcl_cs08_currency IMPLEMENTATION.
  METHOD convert.
    " Aktuelles Zielfeld ist DDIC CURR(10,2). Ein ABAP-Packed-Feld kann
    " technisch eine zusaetzliche Ziffer halten; deshalb explizite DB-Grenze.
    CONSTANTS lc_max_amount TYPE decfloat34 VALUE '99999999.99'.
    rs_result-rate_date = iv_date.

    " Keine Zielwaehrung bedeutet: keine Umrechnung angefordert.
    " Ein bisheriger Zielbetrag wird durch den Aufrufer auf initial gesetzt.
    IF iv_target IS INITIAL.
      rs_result-ok = abap_true.
      RETURN.
    ENDIF.

    IF rs_result-rate_date IS INITIAL.
      rs_result-rate_date = cl_abap_context_info=>get_system_date( ).
    ENDIF.

    IF iv_source IS INITIAL.
      rs_result-error_text = 'Bitte wählen Sie die Ausgangswährung aus.'.
      RETURN.
    ENDIF.

    DATA(lv_source) = to_upper( iv_source ).
    DATA(lv_target) = to_upper( iv_target ).

    " Bewusst kleine Uebung: Diese vier Waehrungen haben zwei Nachkommastellen.
    " Keine falsche pauschale Behandlung von z. B. JPY oder KWD.
    CASE lv_source.
      WHEN 'EUR' OR 'USD' OR 'GBP' OR 'CHF'.
      WHEN OTHERS.
        rs_result-error_text = 'Diese Übungsumrechnung unterstützt EUR, USD, GBP und CHF.'.
        RETURN.
    ENDCASE.
    CASE lv_target.
      WHEN 'EUR' OR 'USD' OR 'GBP' OR 'CHF'.
      WHEN OTHERS.
        rs_result-error_text = 'Diese Übungsumrechnung unterstützt EUR, USD, GBP und CHF.'.
        RETURN.
    ENDCASE.

    IF lv_source = lv_target.
      rs_result-amount = iv_amount.
      rs_result-ok = abap_true.
      RETURN.
    ENDIF.

    SELECT FROM zcs08_exchrates
      FIELDS rate
      WHERE source_currency = @lv_source
        AND target_currency = @lv_target
        AND valid_from <= @rs_result-rate_date
      ORDER BY valid_from DESCENDING
      INTO TABLE @DATA(lt_rates)
      UP TO 1 ROWS.

    IF lt_rates IS INITIAL.
      rs_result-error_text = |Kein Übungskurs für { lv_source } nach { lv_target } am gewählten Datum hinterlegt.|.
      RETURN.
    ENDIF.

    DATA(lv_rate) = lt_rates[ 1 ]-rate.
    IF lv_rate <= 0.
      rs_result-error_text = 'Der hinterlegte Übungskurs muss größer als null sein.'.
      RETURN.
    ENDIF.

    TRY.
        DATA(lv_amount) = CONV decfloat34( iv_amount ) * CONV decfloat34( lv_rate ).
        DATA(lv_rounded) = round( val = lv_amount dec = 2 mode = cl_abap_math=>round_half_up ).
        IF abs( lv_rounded ) > lc_max_amount.
          rs_result-error_text = 'Der umgerechnete Betrag passt nicht in das Zielfeld.'.
          RETURN.
        ENDIF.
        rs_result-amount = EXACT #( lv_rounded ).
        rs_result-ok = abap_true.
      CATCH cx_sy_conversion_error cx_sy_arithmetic_error.
        CLEAR rs_result-amount.
        rs_result-error_text = 'Der umgerechnete Betrag passt nicht in das Zielfeld.'.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

