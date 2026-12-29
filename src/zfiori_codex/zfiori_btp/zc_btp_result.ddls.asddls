@EndUserText.label: 'Verarbeitungsergebnis'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZC_BTP_Result
  as projection on ZI_BTP_Result
{
  key SourceSystem,
  key ExternalMessageID,

      @EndUserText.label: 'Lieferreferenz'
      @UI.identification: [ { position: 10 } ]
      DeliveryRef,

      @EndUserText.label: 'Verarbeitetes Material'
      @UI.identification: [ { position: 20 } ]
      MaterialID,

      @EndUserText.label: 'Menge in Stück'
      @UI.identification: [ { position: 30 } ]
      QuantityInPieces,

      @EndUserText.label: 'Verarbeitet am'
      @UI.identification: [ { position: 40 } ]
      ProcessedAt,

      _Message : redirected to parent ZC_BTP_Message
}
