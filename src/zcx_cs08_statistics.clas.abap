CLASS zcx_cs08_statistics DEFINITION
  PUBLIC INHERITING FROM cx_static_check FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    DATA error_text TYPE string READ-ONLY.

    METHODS constructor
      IMPORTING
        iv_text  TYPE string
        previous TYPE REF TO cx_root OPTIONAL.

    METHODS get_text REDEFINITION.

ENDCLASS.

CLASS zcx_cs08_statistics IMPLEMENTATION.
  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    error_text = iv_text.
  ENDMETHOD.

  METHOD get_text.
    result = error_text.
  ENDMETHOD.
ENDCLASS.

