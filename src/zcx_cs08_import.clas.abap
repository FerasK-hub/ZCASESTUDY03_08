CLASS zcx_cs08_import DEFINITION
  PUBLIC
  INHERITING FROM cx_static_check
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_t100_message .
    INTERFACES if_t100_dyn_msg .

 DATA error_text TYPE string READ-ONLY.

    METHODS constructor
      IMPORTING iv_text  TYPE string
                previous TYPE REF TO cx_root OPTIONAL.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcx_cs08_import IMPLEMENTATION.


 METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    error_text = iv_text.
  ENDMETHOD.

ENDCLASS.
