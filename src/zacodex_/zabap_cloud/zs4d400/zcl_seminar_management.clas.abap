CLASS zcl_seminar_management DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_seminar_management IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.

    TRY.

        DATA(seminar_a1) = NEW lcl_seminar(
          iv_id          = 'A'
          iv_description = 'ABAP Grundlagen'
          iv_capacity    = 10
        ).

        out->write( 'Seminar A erfolgreich erstellt.' ).

        DATA(seminar_b) = NEW lcl_seminar(
          iv_id          = 'B'
          iv_description = 'CDS Grundlagen'
          iv_capacity    = 5
        ).

        out->write( 'Seminar B erfolgreich erstellt.' ).

        DATA(seminar_c) = NEW lcl_seminar(
          iv_id          = 'C'
          iv_description = 'UI5 Grundlagen'
          iv_capacity    = 25
        ).

      CATCH lcx_invalid_seminar INTO DATA(error1).
        out->write( error1->reason ).

    ENDTRY.

    TRY.

        DATA(seminar_a) = NEW lcl_seminar(
          iv_id          = 'A'
          iv_description = 'ABAP Grundlagen'
          iv_capacity    = 10
        ).

        seminar_a->book( 4 ).
        out->write( seminar_a->get_info( ) ).

        seminar_a->book( 6 ).
        out->write( seminar_a->get_info( ) ).

        seminar_a->cancel( 3 ).
        out->write( seminar_a->get_info( ) ).

        seminar_a->book( 2 ).
        out->write( seminar_a->get_info( ) ).

      CATCH lcx_invalid_seminar INTO DATA(error).
        out->write( error->reason ).

    ENDTRY.

TRY.

      DATA(seminar_a3) = NEW lcl_seminar(
        iv_id          = 'A'
        iv_description = 'ABAP Grundlagen'
        iv_capacity    = 10
      ).

      DATA(seminar_b3) = NEW lcl_seminar(
        iv_id          = 'B'
        iv_description = 'CDS Grundlagen'
        iv_capacity    = 5
      ).

      seminar_a3->book( 4 ).
      seminar_b3->book( 2 ).

      " Zweite Referenz auf dasselbe Objekt
      DATA(seminar_alias) = seminar_a3.

      seminar_alias->book( 3 ).

      out->write( seminar_a3->get_info( ) ).
      out->write( seminar_b3->get_info( ) ).
      out->write( seminar_alias->get_info( ) ).

      " Ungültigen Anlageversuch testen
      DATA(seminar_c3) = NEW lcl_seminar(
        iv_id          = 'C'
        iv_description = 'UI5 Grundlagen'
        iv_capacity    = 25
      ).

    CATCH lcx_invalid_seminar INTO DATA(error3).
      out->write( error3->reason ).

  ENDTRY.


    out->write( lcl_seminar=>get_instance_count( ) ).

  ENDMETHOD.

ENDCLASS.
