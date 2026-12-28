@EndUserText.label: 'EWM-Demo: Entnahme bestätigen'
define abstract entity ZA_EWM_CONFIRM_PICK
{
  @EndUserText.label: 'Entnommene Menge in der Basiseinheit der Aufgabe'
  ConfirmedQty : abap.dec(13,3);

  @EndUserText.label: 'Fehlmengengrund'
  ReasonCode   : abap.char(20);
}
