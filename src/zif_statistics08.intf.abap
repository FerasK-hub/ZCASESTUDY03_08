INTERFACE zif_statistics08 PUBLIC.

  METHODS averageSales
    IMPORTING
      iv_customerid     TYPE zcs08_customers-customerid
      iv_year           TYPE i
      iv_currency       TYPE zcs08_custorders-currency
    RETURNING
      VALUE(rv_average) TYPE decfloat34.

  METHODS maxSales
    IMPORTING
      iv_customerid     TYPE zcs08_customers-customerid
      iv_currency       TYPE zcs08_custorders-currency
    RETURNING
      VALUE(rv_maximum) TYPE decfloat34.

  METHODS daySales
    IMPORTING
      iv_year                 TYPE i
      iv_currency             TYPE zcs08_custorders-currency
      iv_key_date             TYPE d
    RETURNING
      VALUE(rv_daily_average) TYPE decfloat34.

ENDINTERFACE.
