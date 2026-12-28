@EndUserText.label: 'Parameter für Auftragsabschluss'
define abstract entity ZA_CSPM_Close
{
  @EndUserText.label: 'Ursache'
  CauseText   : abap.char(255);

  @EndUserText.label: 'Maßnahme'
  MeasureText : abap.char(255);
}
