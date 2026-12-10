CLASS zcl_statistics08 DEFINITION
  PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES zif_statistics08.

  PRIVATE SECTION.
    CLASS-METHODS get_year_start
      IMPORTING iv_year        TYPE i
      RETURNING VALUE(rv_date) TYPE d.

ENDCLASS.

CLASS zcl_statistics08 IMPLEMENTATION.

  METHOD get_year_start.

    CHECK iv_year >= 1 AND iv_year <= 9999.

    rv_date = CONV d(
      |{ iv_year WIDTH = 4 ALIGN = RIGHT PAD = '0' }0101| ).

  ENDMETHOD.

  METHOD zif_statistics08~averageSales.

    DATA(lv_date_from) = get_year_start( iv_year ).
    CHECK lv_date_from IS NOT INITIAL.

    DATA(lv_date_to) = lv_date_from.
    lv_date_to+4(4) = '1231'.

    SELECT FROM zcs08_custorders
      FIELDS SUM( order_total ) AS total_sales,
             COUNT( * ) AS order_count
      WHERE customerid = @iv_customerid
        AND currency = @iv_currency
        AND order_date BETWEEN @lv_date_from AND @lv_date_to
      INTO @DATA(ls_totals).

    IF ls_totals-order_count > 0.
      rv_average = CONV decfloat34( ls_totals-total_sales )
                 / CONV decfloat34( ls_totals-order_count ).
    ENDIF.

  ENDMETHOD.

  METHOD zif_statistics08~maxSales.

    SELECT FROM zcs08_custorders
      FIELDS MAX( order_total ) AS maximum
      WHERE customerid = @iv_customerid
        AND currency = @iv_currency
      INTO @DATA(lv_maximum).

    rv_maximum = CONV decfloat34( lv_maximum ).

  ENDMETHOD.

  METHOD zif_statistics08~daySales.

    DATA(lv_date_from) = get_year_start( iv_year ).
    CHECK lv_date_from IS NOT INITIAL.

    DATA(lv_year_end) = lv_date_from.
    lv_year_end+4(4) = '1231'.

    DATA(lv_date_to) = iv_key_date.
    IF lv_date_to IS INITIAL.
      lv_date_to = cl_abap_context_info=>get_system_date( ).
    ENDIF.

    " Bei abgeschlossenen Jahren maximal bis zum Jahresende rechnen.
    IF lv_date_to > lv_year_end.
      lv_date_to = lv_year_end.
    ENDIF.

    " Fuer ein zukuenftiges Geschaeftsjahr gibt es noch keine Tage.
    CHECK lv_date_to >= lv_date_from.

    " T191 verwendet 297 Tage bis einschliesslich 24.10.2023.
    DATA(lv_days) = lv_date_to - lv_date_from + 1.

    " Bewusst ohne Kundenfilter: T191 verlangt den Gesamtumsatz.
    SELECT FROM zcs08_custorders
      FIELDS SUM( order_total ) AS total_sales
      WHERE currency = @iv_currency
        AND order_date BETWEEN @lv_date_from AND @lv_date_to
      INTO @DATA(lv_total_sales).

    rv_daily_average = CONV decfloat34( lv_total_sales )
                     / CONV decfloat34( lv_days ).

  ENDMETHOD.

ENDCLASS.

