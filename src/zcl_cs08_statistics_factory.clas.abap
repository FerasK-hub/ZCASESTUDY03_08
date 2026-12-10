CLASS zcl_cs08_statistics_factory DEFINITION
  PUBLIC FINAL CREATE PRIVATE.

  PUBLIC SECTION.
    CLASS-METHODS get_instance
      RETURNING VALUE(ro_statistics) TYPE REF TO zif_statistics08
      RAISING   zcx_cs08_statistics.

ENDCLASS.

CLASS zcl_cs08_statistics_factory IMPLEMENTATION.

  METHOD get_instance.

    CONSTANTS lc_interface TYPE zcs08_statistic-interface_name
                          VALUE 'ZIF_STATISTICS08'.

    SELECT SINGLE FROM zcs08_statistic
      FIELDS class_name
      WHERE interface_name = @lc_interface
      INTO @DATA(lv_configured_class).

    IF sy-subrc <> 0 OR lv_configured_class IS INITIAL.
      RAISE EXCEPTION TYPE zcx_cs08_statistics
        EXPORTING
          iv_text = 'Keine Statistikklasse für ZIF_STATISTICS08 konfiguriert.'.
    ENDIF.

    DATA(lv_class_name) = to_upper( condense( val = lv_configured_class ) ).
    DATA lo_type TYPE REF TO cl_abap_typedescr.

    " Klassische RTTI-Ausnahme explizit behandeln, bevor ein Objekt entsteht.
    CALL METHOD cl_abap_typedescr=>describe_by_name
      EXPORTING
        p_name         = lv_class_name
      RECEIVING
        p_descr_ref    = lo_type
      EXCEPTIONS
        type_not_found = 1
        OTHERS         = 2.

    IF sy-subrc <> 0 OR lo_type IS NOT BOUND.
      RAISE EXCEPTION TYPE zcx_cs08_statistics
        EXPORTING
          iv_text = |Klasse { lv_class_name } wurde nicht gefunden.|.
    ENDIF.

    IF lo_type->kind <> cl_abap_typedescr=>kind_class.
      RAISE EXCEPTION TYPE zcx_cs08_statistics
        EXPORTING
          iv_text = |{ lv_class_name } ist keine Klasse.|.
    ENDIF.

    DATA(lo_class) = CAST cl_abap_classdescr( lo_type ).

    IF NOT line_exists( lo_class->interfaces[ name = lc_interface ] ).
      RAISE EXCEPTION TYPE zcx_cs08_statistics
        EXPORTING
          iv_text = |Klasse { lv_class_name } implementiert ZIF_STATISTICS08 nicht.|.
    ENDIF.

    TRY.
        CREATE OBJECT ro_statistics TYPE (lv_class_name).
      CATCH cx_root INTO DATA(lx_error).
        RAISE EXCEPTION TYPE zcx_cs08_statistics
          EXPORTING
            iv_text  = |Klasse { lv_class_name } konnte nicht erzeugt werden: { lx_error->get_text( ) }|
            previous = lx_error.
    ENDTRY.

  ENDMETHOD.

ENDCLASS.

