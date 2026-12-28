@EndUserText.label: 'EWM-Demo: Alternativplatz zuweisen'
define abstract entity ZA_EWM_ASSIGN_ALTERNATIVE
{
  @EndUserText.label: 'Alternativplatz'
  @Consumption.valueHelpDefinition: [{
    entity: { name: 'ZC_EWM_ALT_BIN_VH', element: 'BinID' },
    additionalBinding: [
      { localElement: 'ContextDemandUUID',   element: 'DemandUUID',   usage: #FILTER },
      { localElement: 'ContextSourceTaskNo', element: 'SourceTaskNo', usage: #FILTER }
    ]
  }]
  AlternativeBinID : abap.char(18);

  @UI.hidden: true
  @UI.defaultValue: #( 'ELEMENT_OF_REFERENCED_ENTITY: DemandUUID' )
  ContextDemandUUID : sysuuid_x16;

  @UI.hidden: true
  @UI.defaultValue: #( 'ELEMENT_OF_REFERENCED_ENTITY: SourceTaskNo' )
  ContextSourceTaskNo : abap.int4;
}
