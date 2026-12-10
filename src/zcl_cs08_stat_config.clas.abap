CLASS zcl_cs08_stat_config DEFINITION
  PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_cs08_stat_config IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.

    SELECT SINGLE FROM zcs08_statistic
      FIELDS *
      WHERE interface_name = 'ZIF_STATISTICS08'
      INTO @DATA(ls_existing).

    IF sy-subrc = 0.
      out->write( 'Konfiguration bereits vorhanden; Eintrag beibehalten.' ).
      out->write( ls_existing ).
      RETURN.
    ENDIF.

    DATA ls_config TYPE zcs08_statistic.
    ls_config-interface_name = 'ZIF_STATISTICS08'.
    ls_config-class_name = 'ZCL_STATISTICS08'.
    ls_config-created_by = cl_abap_context_info=>get_user_technical_name( ).
    ls_config-local_last_changed_by = ls_config-created_by.
    GET TIME STAMP FIELD ls_config-created_at.
    ls_config-local_last_changed_at = ls_config-created_at.
    ls_config-last_changed_at = ls_config-created_at.

    INSERT zcs08_statistic FROM @ls_config.
    IF sy-subrc <> 0.
      ROLLBACK WORK.
      out->write( 'Die Konfiguration konnte nicht eingefügt werden.' ).
      RETURN.
    ENDIF.

    COMMIT WORK.
    out->write( 'Konfiguration angelegt: ZIF_STATISTICS08 -> ZCL_STATISTICS08.' ).
    out->write( 'Keine Kunden, Bestellungen oder Nummernkreise geändert.' ).

  ENDMETHOD.
ENDCLASS.

