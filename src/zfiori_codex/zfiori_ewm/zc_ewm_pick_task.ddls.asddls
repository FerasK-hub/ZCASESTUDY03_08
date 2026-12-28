@EndUserText.label: 'Mobile Kommissionierung: Aufgaben'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZC_EWM_PICK_TASK
  as projection on ZR_EWM_TASK
{
  key DemandUUID,
  key TaskNo,
      _Demand.WarehouseID as WarehouseID,
      _Demand.ProductID   as ProductID,
      SourceBinID,
      BaseUom,
      PlannedQty,
      ConfirmedQty,
      Status,
      ConfirmedBy,
      ConfirmedAt,
      LocalLastChangedAt,

      _Demand : redirected to parent ZC_EWM_PICK_DEMAND
}
