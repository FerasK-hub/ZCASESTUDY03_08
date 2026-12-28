@EndUserText.label: 'EWM-Demo: Kommissionierbedarfe'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZR_EWM_DEMAND
  as select from zewm_demand as demand
 
  composition [0..*] of ZR_EWM_TASK     as _Tasks
 
  composition [0..*] of ZR_EWM_SHORTAGE as _Shortages
 
  association [0..*] to ZR_EWM_STOCK as _Stocks
    on  $projection.WarehouseID = _Stocks.WarehouseID
    and $projection.ProductID   = _Stocks.ProductID
    and $projection.BaseUom     = _Stocks.BaseUom

{
  key demand.demand_uuid           as DemandUUID,
      demand.warehouse_id          as WarehouseID,
      demand.product_id            as ProductID,
      demand.base_uom              as BaseUom,

      @Semantics.quantity.unitOfMeasure: 'BaseUom'
      demand.requested_qty         as RequestedQty,
      demand.status                as Status,

      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      demand.local_last_changed_at as LocalLastChangedAt,

      _Tasks,
      _Shortages,
      _Stocks
}
