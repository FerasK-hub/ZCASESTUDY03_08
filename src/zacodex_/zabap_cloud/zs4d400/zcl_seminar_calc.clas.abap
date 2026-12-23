CLASS zcl_seminar_calc DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_oo_adt_classrun .
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_seminar_calc IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.

    " Konstanten
    CONSTANTS:
      c_abap      TYPE p LENGTH 8 DECIMALS 2 VALUE '179.90',
      c_ui5       TYPE p LENGTH 8 DECIMALS 2 VALUE '159.50',
      c_cds       TYPE p LENGTH 8 DECIMALS 2 VALUE '199.00',
      c_catering  TYPE p LENGTH 8 DECIMALS 2 VALUE '20.00',
      c_discount  TYPE p LENGTH 3 DECIMALS 2 VALUE '0.10',
      c_threshold TYPE i VALUE 10.

    " Eingabewerte
    DATA seminar_type TYPE string VALUE `ABAP`.
    DATA days         TYPE i VALUE 2.
    DATA participants TYPE i VALUE 9.

    " Berechnungsvariablen
    DATA:
      daily_price       TYPE p LENGTH 8 DECIMALS 2,
      base_fee          TYPE p LENGTH 8 DECIMALS 2,
      discount_amount   TYPE p LENGTH 8 DECIMALS 2,
      catering_amount   TYPE p LENGTH 8 DECIMALS 2,
      total_amount      TYPE p LENGTH 8 DECIMALS 2,
      amount_per_person TYPE p LENGTH 8 DECIMALS 2.

    " Eingabe normalisieren
    seminar_type = to_upper( condense( seminar_type ) ).

    " Seminartyp prüfen
    CASE seminar_type.
      WHEN 'ABAP'.
        daily_price = c_abap.
      WHEN 'UI5'.
        daily_price = c_ui5.
      WHEN 'CDS'.
        daily_price = c_cds.
      WHEN OTHERS.
        out->write( 'Fehler: Unbekannter Seminartyp.' ).
        RETURN.
    ENDCASE.

    " Seminardauer prüfen
    IF days < 1 OR days > 5.
      out->write( 'Fehler: Erlaubt sind 1 bis 5 Tage.' ).
      RETURN.
    ENDIF.

    " Teilnehmerzahl prüfen
    IF participants < 1 OR participants > 20.
      out->write( 'Fehler: Erlaubt sind 1 bis 20 Teilnehmer.' ).
      RETURN.
    ENDIF.

    " Grundgebühr berechnen
    base_fee = daily_price * days * participants.

    " Gruppenrabatt berechnen
    IF participants >= c_threshold.
      discount_amount = base_fee * c_discount.
    ENDIF.

    " Verpflegung berechnen
    catering_amount = c_catering * days * participants.

    " Gesamtbetrag berechnen
    total_amount = base_fee - discount_amount + catering_amount.

    amount_per_person = total_amount / participants.

    " Ausgabe
    out->write( |Seminartyp: { seminar_type }| ).
    out->write( |Dauer: { days } Tage| ).
    out->write( |Teilnehmer: { participants }| ).
    out->write( |Grundgebühr: { base_fee DECIMALS = 2 } EUR| ).
    out->write( |Rabatt: { discount_amount DECIMALS = 2 } EUR| ).
    out->write( |Verpflegung: { catering_amount DECIMALS = 2 } EUR| ).
    out->write( |Gesamtbetrag: { total_amount DECIMALS = 2 } EUR| ).
    out->write( |Pro Person: { amount_per_person DECIMALS = 2 } EUR| ).



**********************************************************************


    " Interne Tabelle mit Teilnehmerzahlen
    DATA participant_list TYPE TABLE OF i WITH EMPTY KEY.

    participant_list = VALUE #(
                       ( 1 )
                       ( 9 )
                       ( 10 )
                       ( 20 )
                              ).

    " Variablen für die Gesamtauswertung
    DATA:
      offer_count   TYPE i,
      sum_total     TYPE p LENGTH 8 DECIMALS 2,
      average_total TYPE p LENGTH 8 DECIMALS 2.

    " Feste Eingabewerte für den Serienlauf
    seminar_type = 'ABAP'.
    days = 2.
    daily_price = c_abap.

    out->write( '--- Serienlauf ---' ).

    LOOP AT participant_list INTO participants.

      CLEAR discount_amount.

      base_fee = daily_price * days * participants.

      IF participants >= c_threshold.
        discount_amount = base_fee * c_discount.
      ENDIF.

      catering_amount = c_catering * days * participants.

      total_amount = base_fee - discount_amount + catering_amount.

      amount_per_person = total_amount / participants.

      " Gesamtauswertung aktualisieren
      offer_count += 1.
      sum_total += total_amount.

      " Angebot ausgeben
      out->write(
        |Teilnehmer: { participants }, Gesamt: { total_amount DECIMALS = 2 } EUR|
      ).

    ENDLOOP.

    " Durchschnitt berechnen
    IF offer_count > 0.
      average_total = sum_total / offer_count.
    ENDIF.

    " Gesamtauswertung ausgeben
    out->write( '--- Gesamtauswertung ---' ).
    out->write( |Anzahl Angebote: { offer_count }| ).
    out->write( |Summe: { sum_total DECIMALS = 2 } EUR| ).
    out->write( |Durchschnitt: { average_total DECIMALS = 2 } EUR| ).


  ENDMETHOD.

ENDCLASS.
