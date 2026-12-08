CLASS zcl_cs08_import_test DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

    TYPES tt_source TYPE STANDARD TABLE OF ztl_00_casestudy
                    WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_parsed,
        company    TYPE string,
        street     TYPE string,
        postcode   TYPE string,
        city       TYPE string,
        medium     TYPE string,
        value1     TYPE string,
        value2     TYPE string,
        error_text TYPE string,
      END OF ty_parsed,
      tt_parsed TYPE STANDARD TABLE OF ty_parsed WITH EMPTY KEY.

    METHODS read_source
      RETURNING VALUE(rt_source) TYPE tt_source.

    METHODS parse_source
      IMPORTING it_source        TYPE tt_source
      RETURNING VALUE(rt_parsed) TYPE tt_parsed.

    METHODS parse_line
      IMPORTING iv_line          TYPE string
      RETURNING VALUE(rs_parsed) TYPE ty_parsed.

ENDCLASS.


CLASS zcl_cs08_import_test IMPLEMENTATION.

  METHOD if_oo_adt_classrun~main.
    DATA(lt_source) = read_source( ).
    DATA(lt_parsed) = parse_source( lt_source ).
    out->write( lt_parsed ).
  ENDMETHOD.


  METHOD read_source.
    " First step: read ten sample records for inspection.
    SELECT FROM ztl_00_casestudy
      FIELDS *
      ORDER BY PRIMARY KEY
      INTO TABLE @rt_source
      UP TO 10 ROWS.
  ENDMETHOD.


  METHOD parse_source.
    LOOP AT it_source INTO DATA(ls_source).
      APPEND parse_line( CONV string( ls_source-import ) )
        TO rt_parsed.
    ENDLOOP.
  ENDMETHOD.


  METHOD parse_line.
    DATA lt_fields TYPE STANDARD TABLE OF string WITH EMPTY KEY.
    DATA(lv_rest) = iv_line.

    DO.
      " Read a complete quoted or unquoted field and its delimiter.
      " Quotes inside a quoted field are escaped as two quotes.
      FIND FIRST OCCURRENCE OF PCRE
        '^("(?:[^"]|"")*"|[^";]*)(;|$)'
        IN lv_rest
        MATCH LENGTH DATA(lv_length)
        SUBMATCHES DATA(lv_token) DATA(lv_separator).

      IF sy-subrc <> 0.
        rs_parsed-error_text =
          'Ungueltiges CSV: Anfuehrungszeichen oder Trennzeichen pruefen'.
        RETURN.
      ENDIF.

      IF lv_token CP '"*'.
        lv_token = substring(
          val = lv_token
          off = 1
          len = strlen( lv_token ) - 2 ).
        REPLACE ALL OCCURRENCES OF '""' IN lv_token WITH '"'.
      ENDIF.

      APPEND lv_token TO lt_fields.

      IF lv_separator IS INITIAL.
        IF lv_length <> strlen( lv_rest ).
          rs_parsed-error_text = 'Ungueltiges CSV-Zeilenende'.
          RETURN.
        ENDIF.
        EXIT.
      ENDIF.

      " An empty remainder is deliberately parsed once more:
      " a trailing semicolon represents a final empty field.
      lv_rest = substring( val = lv_rest off = lv_length ).
    ENDDO.

    IF lines( lt_fields ) <> 7.
      rs_parsed-error_text =
        |Erwartet: 7 CSV-Spalten; gefunden: { lines( lt_fields ) }|.
      RETURN.
    ENDIF.

    rs_parsed-company  = lt_fields[ 1 ].
    rs_parsed-street   = lt_fields[ 2 ].
    rs_parsed-postcode = lt_fields[ 3 ].
    rs_parsed-city     = lt_fields[ 4 ].
    rs_parsed-medium   = lt_fields[ 5 ].
    rs_parsed-value1   = lt_fields[ 6 ].
    rs_parsed-value2   = lt_fields[ 7 ].
  ENDMETHOD.

ENDCLASS.

