CLASS zcl_cs08_import_job DEFINITION
  PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_apj_dt_exec_object.
    INTERFACES if_apj_rt_exec_object.
    INTERFACES if_oo_adt_classrun.

ENDCLASS.

CLASS zcl_cs08_import_job IMPLEMENTATION.

  METHOD if_apj_dt_exec_object~get_parameters.
    CLEAR et_parameter_def.
    CLEAR et_parameter_val.
  ENDMETHOD.

  METHOD if_apj_rt_exec_object~execute.

    TRY.
        DATA(lo_import) = NEW zcl_cs08_import( ).
        lo_import->run_import( ).

      CATCH zcx_cs08_import INTO DATA(lx_import).
        RAISE EXCEPTION TYPE cx_apj_rt_content
          EXPORTING previous = lx_import.

      CATCH cx_root INTO DATA(lx_runtime).
        RAISE EXCEPTION TYPE cx_apj_rt_content
          EXPORTING previous = lx_runtime.
    ENDTRY.

  ENDMETHOD.

  METHOD if_oo_adt_classrun~main.
    DATA(lo_import) = NEW zcl_cs08_import( ).
    lo_import->if_oo_adt_classrun~main( out = out ).
  ENDMETHOD.

ENDCLASS.
