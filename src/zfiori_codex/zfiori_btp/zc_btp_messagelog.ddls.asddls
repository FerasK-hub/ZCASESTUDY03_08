@EndUserText.label: 'Meldungshistorie'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZC_BTP_MessageLog
  as projection on ZI_BTP_MessageLog
{
  key SourceSystem,
  key ExternalMessageID,

      @EndUserText.label: 'Nr.'
      @UI.lineItem: [ { position: 10 } ]
  key EventNo,

      @EndUserText.label: 'Zeitpunkt'
      @UI.lineItem: [ { position: 20 } ]
      EventAt,

      @EndUserText.label: 'Ereignis'
      @UI.lineItem: [ { position: 30, importance: #HIGH } ]
      EventType,

      @EndUserText.label: 'Ausgang'
      @UI.lineItem: [ { position: 40, importance: #HIGH } ]
      Outcome,

      @EndUserText.label: 'Fehlercode'
      @UI.lineItem: [ { position: 50 } ]
      ErrorCode,

      @EndUserText.label: 'Verwendetes Material'
      @UI.lineItem: [ { position: 60 } ]
      UsedMaterialRef,

      @EndUserText.label: 'Material vor Korrektur'
      @UI.lineItem: [ { position: 70 } ]
      OldMaterialRef,

      @EndUserText.label: 'Material nach Korrektur'
      @UI.lineItem: [ { position: 80 } ]
      NewMaterialRef,

      @EndUserText.label: 'Benutzer'
      @UI.lineItem: [ { position: 90 } ]
      EventBy,

      _Message : redirected to parent ZC_BTP_Message
}
