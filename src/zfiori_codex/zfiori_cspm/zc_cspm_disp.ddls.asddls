@EndUserText.label: 'Serviceleitstand für Kundenanlagen'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZC_CSPM_DISP
  provider contract transactional_query
  as projection on ZI_CSPM_Order
 
  association [0..*] to ZI_CSPM_History as _History
    on $projection.OrderUUID = _History.ContextOrderUUID
    
{
  key OrderUUID,

  @Consumption.valueHelpDefinition: [
    { entity: { name: 'ZI_CSPM_ASSET', element: 'AssetId' } }
  ]
  @ObjectModel.text.element: ['AssetName']
      AssetId,
      _Asset.AssetName              as AssetName,
      _Asset.InstallationSite       as InstallationSite,
      _Asset.CustomerId             as CustomerId,
      _Asset._Customer.CustomerName as CustomerName,

  @Consumption.valueHelpDefinition: [
    { entity: { name: 'ZI_CSPM_FAULT', element: 'FaultTypeId' } }
  ]
  @ObjectModel.text.element: ['FaultTypeName']
      FaultTypeId,
      _Fault.FaultTypeName          as FaultTypeName,

  @ObjectModel.text.element: ['TechnicianName']
      TechnicianId,
      _Technician.TechnicianName    as TechnicianName,

      ShortText,
      FaultDetails,
      Status,
      Priority,
      CauseText,
      MeasureText,

  @Semantics.systemDateTime.createdAt: true
      ReportedAt,

      AssignedAt,
      StartedAt,
      CompletedAt,

  @Semantics.systemDateTime.localInstanceLastChangedAt: true
      LocalLastChangedAt,


      _History
      
}
