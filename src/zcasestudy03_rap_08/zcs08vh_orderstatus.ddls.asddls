@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Bestellstatus-Auswahl'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.resultSet.sizeCategory: #XS

define view entity ZCS08VH_ORDERSTATUS
  as select from zcs08_ordstatus
{
      @EndUserText.label: 'Bestellstatus'
      @ObjectModel.text.element: ['StatusText']
      @UI.textArrangement: #TEXT_ONLY
  key status      as Status,

      @EndUserText.label: 'Bezeichnung'
      @Semantics.text: true
      status_text as StatusText
}
