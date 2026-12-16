CLASS zcl_cs08_vh_text_setup DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_cs08_vh_text_setup IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    TRY.
        DATA lt_vip_texts TYPE STANDARD TABLE OF zcs08_vip_txt WITH EMPTY KEY.
        lt_vip_texts = VALUE #(
          ( vip = 'X' language = 'D' vip_text = 'Ja' )
          ( vip = 'X' language = 'E' vip_text = 'Yes' )
          ( vip = ' ' language = 'D' vip_text = 'Nein' )
          ( vip = ' ' language = 'E' vip_text = 'No' )
        ).
        INSERT zcs08_vip_txt FROM TABLE @lt_vip_texts ACCEPTING DUPLICATE KEYS.
        DATA(lv_vip_inserted) = sy-dbcnt.

        DATA lt_status_texts TYPE STANDARD TABLE OF zcs08_ordst_txt WITH EMPTY KEY.
        lt_status_texts = VALUE #(
          ( status = 'BN' language = 'D' status_text = 'Neu' )
          ( status = 'BN' language = 'E' status_text = 'New' )
          ( status = 'BO' language = 'D' status_text = 'Nicht bezahlt' )
          ( status = 'BO' language = 'E' status_text = 'Unpaid' )
          ( status = 'BB' language = 'D' status_text = 'Bezahlt' )
          ( status = 'BB' language = 'E' status_text = 'Paid' )
          ( status = 'BA' language = 'D' status_text = 'Ausgeliefert' )
          ( status = 'BA' language = 'E' status_text = 'Delivered' )
          ( status = 'BS' language = 'D' status_text = 'Storniert' )
          ( status = 'BS' language = 'E' status_text = 'Canceled' )
        ).
        INSERT zcs08_ordst_txt FROM TABLE @lt_status_texts ACCEPTING DUPLICATE KEYS.
        DATA(lv_status_inserted) = sy-dbcnt.

        COMMIT WORK.
        out->write( |Neue VIP-Texte: { lv_vip_inserted }| ).
        out->write( |Neue Status-Texte: { lv_status_inserted }| ).
      CATCH cx_sy_open_sql_db INTO DATA(lx_sql).
        ROLLBACK WORK.
        out->write( lx_sql->get_text( ) ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.

