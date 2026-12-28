@EndUserText.label: 'Passende Alternativplätze für Fehlmengenfälle'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
define view entity ZC_EWM_ALT_BIN_VH
  as select from ZR_EWM_SHORTAGE as shortage
    inner join ZR_EWM_DEMAND as demand
      on demand.DemandUUID = shortage.DemandUUID
    inner join ZR_EWM_TASK as source_task
      on  source_task.DemandUUID = shortage.DemandUUID
      and source_task.TaskNo     = shortage.SourceTaskNo
    inner join ZR_EWM_STOCK as stock
      on  stock.WarehouseID = demand.WarehouseID
      and stock.ProductID   = demand.ProductID
      and stock.BaseUom     = shortage.BaseUom
    left outer join ZI_EWM_BIN as bin
      on  bin.WarehouseID = stock.WarehouseID
      and bin.BinID       = stock.BinID
{
      @UI.hidden: true
  key shortage.DemandUUID,
      @UI.hidden: true
  key shortage.SourceTaskNo,

      @EndUserText.label: 'Alternativplatz'
  key stock.BinID,
      @EndUserText.label: 'Lagerplatzbeschreibung'
      bin.Description as BinDescription,
      stock.BaseUom,
      @EndUserText.label: 'Verfügbare Menge'
      @Semantics.quantity.unitOfMeasure: 'BaseUom'
      stock.AvailableQty
}
where shortage.Status           = 'OPEN'
  and demand.Status              = 'SHORTAGE_OPEN'
  and source_task.Status         = 'SHORT_PICK'
  and shortage.ShortageQty       > 0
  and stock.BinID                <> source_task.SourceBinID
  and stock.AllocationBlocked    <> 'X'
  and stock.AvailableQty          >= shortage.ShortageQty
