@EndUserText.label: 'Integrationsmonitor'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@UI.headerInfo: {
  typeName: 'Meldung',
  typeNamePlural: 'Meldungen',
  title: { type: #STANDARD, value: 'ExternalMessageID' },
  description: { type: #STANDARD, value: 'DeliveryRef' }
}
define root view entity ZC_BTP_Message
  provider contract transactional_query
  as projection on ZI_BTP_Message
{
      @UI.facet: [
        { id: 'MessageDetails', type: #FIELDGROUP_REFERENCE, targetQualifier: 'MessageDetails',
          label: 'Meldungsdaten', position: 10 },
        { id: 'History', type: #LINEITEM_REFERENCE, targetElement: '_History',
          label: 'Historie', position: 20 },
        { id: 'Result', type: #IDENTIFICATION_REFERENCE, targetElement: '_Result',
          label: 'Verarbeitungsergebnis', position: 30 }
      ]
      @EndUserText.label: 'Quellsystem'
      @UI.lineItem: [ { position: 20, importance: #HIGH } ]
      @UI.selectionField: [ { position: 20 } ]
      @UI.fieldGroup: [ { qualifier: 'MessageDetails', position: 20 } ]
  key SourceSystem,

      @EndUserText.label: 'Externe Meldungs-ID'
      @UI.lineItem: [ { position: 10, importance: #HIGH } ]
      @UI.selectionField: [ { position: 30 } ]
      @UI.fieldGroup: [ { qualifier: 'MessageDetails', position: 10 } ]
      @UI.identification: [
        { position: 10, type: #FOR_ACTION, dataAction: 'CorrectMaterial',
          label: 'Material korrigieren' },
        { position: 20, type: #FOR_ACTION, dataAction: 'Reprocess',
          label: 'Erneut verarbeiten' }
      ]
  key ExternalMessageID,

      @EndUserText.label: 'Lieferreferenz'
      @UI.lineItem: [ { position: 30 } ]
      @UI.fieldGroup: [ { qualifier: 'MessageDetails', position: 30 } ]
      DeliveryRef,

      @EndUserText.label: 'Status'
      @ObjectModel.text.element: ['StatusText']
      @UI.textArrangement: #TEXT_ONLY
      @UI.lineItem: [ { position: 40, importance: #HIGH } ]
      @UI.selectionField: [ { position: 10 } ]
      @UI.fieldGroup: [ { qualifier: 'MessageDetails', position: 40 } ]
      Status,

      @UI.hidden: true
      StatusText,

      @EndUserText.label: 'Aktueller Fehlercode'
      @UI.lineItem: [ { position: 50 } ]
      @UI.fieldGroup: [ { qualifier: 'MessageDetails', position: 50 } ]
      LastErrorCode,

      @EndUserText.label: 'Originalmaterial'
      @UI.fieldGroup: [ { qualifier: 'MessageDetails', position: 60 } ]
      OriginalMaterialRef,

      @EndUserText.label: 'Korrigiertes Material'
      @UI.fieldGroup: [ { qualifier: 'MessageDetails', position: 70 } ]
      CorrectedMaterialID,

      @EndUserText.label: 'Menge in Stück'
      @UI.fieldGroup: [ { qualifier: 'MessageDetails', position: 80 } ]
      QuantityInPieces,

      @EndUserText.label: 'Empfangen am'
      @UI.lineItem: [ { position: 60 } ]
      @UI.fieldGroup: [ { qualifier: 'MessageDetails', position: 90 } ]
      ReceivedAt,

      @UI.hidden: true
      LocalLastChangedAt,

      _History : redirected to composition child ZC_BTP_MessageLog,
      _Result  : redirected to composition child ZC_BTP_Result
}
