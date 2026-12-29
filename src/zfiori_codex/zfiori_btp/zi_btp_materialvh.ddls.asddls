@EndUserText.label: 'Integrationsmonitor - Aktive Materialien'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
@Search.searchable: true
define view entity ZI_BTP_MaterialVH
  as select from zbtp_mat
{
      @EndUserText.label: 'Material'
      @ObjectModel.text.element: ['MaterialDescription']
      @Search.defaultSearchElement: true
  key material_id          as MaterialID,

      @EndUserText.label: 'Materialbezeichnung'
      @Semantics.text: true
      @Search.defaultSearchElement: true
      material_description as MaterialDescription
}
where
  is_active = 'X'
