@EndUserText.label: 'Integrationsmonitor - Materialkorrektur'
define abstract entity ZA_BTP_CorrectMaterial
{
  @EndUserText.label: 'Korrigiertes Material'
  @Consumption.valueHelpDefinition: [
    { entity: { name: 'ZI_BTP_MaterialVH', element: 'MaterialID' } }
  ]
  NewMaterialID : abap.char(40);
}
