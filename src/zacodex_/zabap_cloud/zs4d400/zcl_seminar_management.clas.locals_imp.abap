*"* use this source file for the definition and implementation of
*"* local helper classes, interface definitions and type
*"* declarations
CLASS lcx_invalid_seminar DEFINITION
  INHERITING FROM cx_static_check.

  PUBLIC SECTION.

    DATA reason TYPE string READ-ONLY.

    METHODS constructor
      IMPORTING iv_reason TYPE string.

ENDCLASS.

CLASS lcx_invalid_seminar IMPLEMENTATION.

  METHOD constructor.
    super->constructor( ).
    reason = iv_reason.
  ENDMETHOD.

ENDCLASS.


CLASS lcl_seminar DEFINITION.

  PUBLIC SECTION.

    CONSTANTS:
      c_min_capacity TYPE i VALUE 1,
      c_max_capacity TYPE i VALUE 20.

    METHODS constructor
      IMPORTING
        iv_id          TYPE string
        iv_description TYPE string
        iv_capacity    TYPE i
      RAISING
        lcx_invalid_seminar.


    TYPES: BEGIN OF ty_seminar_info,
             id             TYPE string,
             description    TYPE string,
             capacity       TYPE i,
             occupied_seats TYPE i,
             free_seats     TYPE i,
           END OF ty_seminar_info.

    METHODS book
      IMPORTING iv_seats TYPE i
      RAISING   lcx_invalid_seminar.

    METHODS cancel
      IMPORTING iv_seats TYPE i
      RAISING   lcx_invalid_seminar.

    METHODS get_info
      RETURNING VALUE(rs_info) TYPE ty_seminar_info.

    CLASS-METHODS get_instance_count
      RETURNING VALUE(rv_count) TYPE i.

  PRIVATE SECTION.

    DATA:
      mv_id             TYPE string,
      mv_description    TYPE string,
      mv_capacity       TYPE i,
      mv_occupied_seats TYPE i.

    CLASS-DATA gv_instance_count TYPE i.

ENDCLASS.

CLASS lcl_seminar IMPLEMENTATION.

  METHOD constructor.

    DATA(seminar_id) = condense( iv_id ).
    DATA(description) = condense( iv_description ).

    IF seminar_id IS INITIAL.
      RAISE EXCEPTION NEW lcx_invalid_seminar( iv_reason = 'Seminarkennung darf nicht leer sein.'
                                               ).
    ENDIF.

    IF description IS INITIAL.
      RAISE EXCEPTION NEW lcx_invalid_seminar( iv_reason = 'Seminarbezeichnung darf nicht leer sein.'
                                               ).
    ENDIF.

    IF iv_capacity < c_min_capacity
       OR iv_capacity > c_max_capacity.

      RAISE EXCEPTION NEW lcx_invalid_seminar( iv_reason = 'Kapazität muss zwischen 1 und 20 liegen.'
                                               ).
    ENDIF.

    mv_id             = iv_id.
    mv_description    = iv_description.
    mv_capacity       = iv_capacity.
    mv_occupied_seats = 0.

    gv_instance_count += 1.

  ENDMETHOD.



  METHOD book.

    IF iv_seats <= 0.
      RAISE EXCEPTION NEW lcx_invalid_seminar( iv_reason = 'Buchungsanzahl muss positiv sein.'
                                               ).
    ENDIF.

    IF iv_seats > mv_capacity - mv_occupied_seats.
      RAISE EXCEPTION NEW lcx_invalid_seminar( iv_reason = 'Nicht genügend freie Plätze.'
                                               ).
    ENDIF.

    mv_occupied_seats += iv_seats.

  ENDMETHOD.

  METHOD cancel.

    IF iv_seats <= 0.
      RAISE EXCEPTION NEW lcx_invalid_seminar( iv_reason = 'Stornierungsanzahl muss positiv sein.'
                                               ).
    ENDIF.

    IF iv_seats > mv_occupied_seats.
      RAISE EXCEPTION NEW lcx_invalid_seminar( iv_reason = 'Zu wenige belegte Plätze.'
                                               ).
    ENDIF.

    mv_occupied_seats -= iv_seats.

  ENDMETHOD.

  METHOD get_info.

    rs_info = VALUE #(
      id             = mv_id
      description    = mv_description
      capacity       = mv_capacity
      occupied_seats = mv_occupied_seats
      free_seats     = mv_capacity - mv_occupied_seats
    ).

  ENDMETHOD.



METHOD get_instance_count.
  rv_count = gv_instance_count.
ENDMETHOD.

ENDCLASS.







