@EndUserText.label: 'Parameter für die Statistik'
define abstract entity ZA_CS08_STATPARAM
{

  @EndUserText.label: 'Geschäftsjahr'
  @Consumption.valueHelpDefinition: [{
    entity   : {
      name   : 'ZCS08VH_YEAR',
      element: 'FiscalYear'
    },
    qualifier: 'FiscalYearVH',
    useForValidation: true
  }]
  FiscalYear : abap.int4;

  @EndUserText.label: 'Währung'
  @Consumption.valueHelpDefinition: [{
    entity   : { name: 'I_Currency', element: 'Currency' },
    qualifier: 'StatisticsCurrencyVH',
    useForValidation: true
  }]
  Currency   : abap.cuky;

  @EndUserText.label: 'Stichtag'
  KeyDate    : abap.dats;
}
