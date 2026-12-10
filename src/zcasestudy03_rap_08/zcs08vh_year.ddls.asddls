@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Jahresauswahl für die Statistik'
@Metadata.ignorePropagatedAnnotations: true

define view entity ZCS08VH_YEAR
  as select from I_CalendarYear
{
      @EndUserText.label: 'Geschäftsjahr'
      @UI.lineItem: [{ position: 10 }]
  key cast( CalendarYear as abap.int4 ) as FiscalYear
}
where
  CalendarYear <> '0000'
