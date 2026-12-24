CLASS zcx_s4d401_import DEFINITION
  PUBLIC
  INHERITING FROM cx_static_check
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_t100_message.

    TYPES ty_code TYPE n LENGTH 3.

    CONSTANTS:
      BEGIN OF reason,
        field_count         TYPE ty_code VALUE '001',
        quotes              TYPE ty_code VALUE '002',
        identifier          TYPE ty_code VALUE '003',
        service_level       TYPE ty_code VALUE '004',
        currency            TYPE ty_code VALUE '005',
        number_format       TYPE ty_code VALUE '006',
        decimal_places      TYPE ty_code VALUE '007',
        number_range        TYPE ty_code VALUE '008',
        timestamp           TYPE ty_code VALUE '009',
        time_order          TYPE ty_code VALUE '010',
        description         TYPE ty_code VALUE '011',
        duplicate           TYPE ty_code VALUE '012',
        time_zone           TYPE ty_code VALUE '013',
        local_time          TYPE ty_code VALUE '014',
        decimal_mode        TYPE ty_code VALUE '015',
      END OF reason.

    DATA code TYPE ty_code READ-ONLY.
    DATA field_name TYPE string READ-ONLY.

    "! Erstellt einen Importfehler mit stabilem Fehlercode und T100-Text.
    METHODS constructor
      IMPORTING
        iv_code  TYPE ty_code
        iv_field TYPE string OPTIONAL
        previous TYPE REF TO cx_root OPTIONAL.
ENDCLASS.

CLASS zcx_s4d401_import IMPLEMENTATION.
  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    code = iv_code.
    field_name = iv_field.
    if_t100_message~t100key = VALUE #(
      msgid = 'ZS4D401_IMP'
      msgno = iv_code
      attr1 = 'FIELD_NAME' ).
  ENDMETHOD.
ENDCLASS.

