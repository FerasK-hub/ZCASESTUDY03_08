@EndUserText.label: 'Meine Serviceaufträge'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZC_CSPM_TECH
  provider contract transactional_query
  as projection on ZI_CSPM_Order
{
  key OrderUUID,

  @UI.hidden: true
      TechnicianUser,

      ShortText,
      FaultDetails,
      Status,
      Priority,

  @ObjectModel.text.element: ['AssetName']
      AssetId,
      _Asset.AssetName              as AssetName,
      _Asset.InstallationSite       as InstallationSite,
      _Asset._Customer.CustomerName as CustomerName,

  @ObjectModel.text.element: ['FaultTypeName']
      FaultTypeId,
      _Fault.FaultTypeName          as FaultTypeName,

      ReportedAt,
      AssignedAt,
      StartedAt,
      CompletedAt,
      CauseText,
      MeasureText,

  @Semantics.systemDateTime.localInstanceLastChangedAt: true
      LocalLastChangedAt
}
where TechnicianUser = $session.user
