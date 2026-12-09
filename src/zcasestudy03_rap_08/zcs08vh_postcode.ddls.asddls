@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Postleitzahlen, Länder und Orte'
@Search.searchable: true
define view entity ZCS08VH_POSTCODE
  as select from zcs08_postcodes
{
      @EndUserText.label: 'Land'
      @Search.defaultSearchElement: true
      @UI.lineItem: [ { position: 20 } ]
  key country  as Country,

      @EndUserText.label: 'Postleitzahl'
      @Search.defaultSearchElement: true
      @UI.lineItem: [ { position: 10 } ]
  key postcode as Postcode,

      @EndUserText.label: 'Ort'
      @Search.defaultSearchElement: true
      @UI.lineItem: [ { position: 30 } ]
      city     as City
}
where country <> ''
