CLASS zcl_cs08_order_count DEFINITION
  PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_sadl_exit_calc_element_read.
ENDCLASS.

CLASS zcl_cs08_order_count IMPLEMENTATION.

  METHOD if_sadl_exit_calc_element_read~get_calculation_info.

    IF line_exists(
      it_requested_calc_elements[ table_line = 'ORDERCOUNT' ]
    ).
      INSERT CONV #( 'CUSTOMERID' )
        INTO TABLE et_requested_orig_elements.
    ENDIF.

  ENDMETHOD.

  METHOD if_sadl_exit_calc_element_read~calculate.

    TYPES:
      BEGIN OF ty_customer,
        customerid TYPE zcs08_customers-customerid,
        ordercount TYPE i,
      END OF ty_customer.

    DATA lt_customers TYPE STANDARD TABLE OF ty_customer
                      WITH EMPTY KEY.

    DATA lt_counts TYPE HASHED TABLE OF ty_customer
                   WITH UNIQUE KEY customerid.

    DATA lt_ids TYPE RANGE OF zcs08_customers-customerid.

    lt_customers = CORRESPONDING #( it_original_data ).

    lt_ids = VALUE #(
      FOR customer IN lt_customers
      WHERE ( customerid IS NOT INITIAL )
      ( sign   = 'I'
        option = 'EQ'
        low    = customer-customerid )
    ).

    IF lt_ids IS NOT INITIAL.

      SELECT FROM zcs08_custorders
        FIELDS customerid,
               COUNT(*) AS ordercount
        WHERE customerid IN @lt_ids
        GROUP BY customerid
        INTO TABLE @lt_counts.

    ENDIF.

    LOOP AT lt_customers ASSIGNING FIELD-SYMBOL(<customer>).

      CLEAR <customer>-ordercount.

      READ TABLE lt_counts
        ASSIGNING FIELD-SYMBOL(<count>)
        WITH TABLE KEY customerid = <customer>-customerid.

      IF sy-subrc = 0.
        <customer>-ordercount = <count>-ordercount.
      ENDIF.

    ENDLOOP.

    ct_calculated_data = CORRESPONDING #( lt_customers ).

  ENDMETHOD.

ENDCLASS.
