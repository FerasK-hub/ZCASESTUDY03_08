CLASS zcl_cs08_orderstatus_setup DEFINITION
  PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_cs08_orderstatus_setup IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.

    DATA lt_values TYPE STANDARD TABLE OF zcs08_ordstatus
                   WITH EMPTY KEY.

    lt_values = VALUE #(
      ( status = 'BN' status_text = 'Neu' )
      ( status = 'BO' status_text = 'Nicht bezahlt' )
      ( status = 'BB' status_text = 'Bezahlt' )
      ( status = 'BA' status_text = 'Ausgeliefert' )
      ( status = 'BS' status_text = 'Storniert' )
    ).

    INSERT zcs08_ordstatus FROM TABLE @lt_values
      ACCEPTING DUPLICATE KEYS.
    COMMIT WORK.

    SELECT FROM zcs08_ordstatus
      FIELDS status, status_text
      ORDER BY status
      INTO TABLE @DATA(lt_actual).

    out->write( lt_actual ).

  ENDMETHOD.
ENDCLASS.
