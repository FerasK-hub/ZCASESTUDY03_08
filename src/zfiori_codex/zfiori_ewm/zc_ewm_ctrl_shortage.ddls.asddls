@EndUserText.label: 'Lagerleitstand: Fehlmengenfälle'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZC_EWM_CTRL_SHORTAGE
  as projection on ZR_EWM_SHORTAGE
{
  key DemandUUID,
  key SourceTaskNo,
      _Demand.WarehouseID       as WarehouseID,
      _Demand.ProductID         as ProductID,
      _SourceTask.SourceBinID   as SourceBinID,
      _FollowUpTask.SourceBinID as AlternativeBinID,
      BaseUom,
      ShortageQty,
      ReasonCode,
      Status,
      FollowUpTaskNo,
      AssignedBy,
      AssignedAt,
      LocalLastChangedAt,

      _Demand       : redirected to parent ZC_EWM_CTRL_DEMAND,
      _SourceTask   : redirected to ZC_EWM_CTRL_TASK,
      _FollowUpTask : redirected to ZC_EWM_CTRL_TASK
}
