@EndUserText.label: 'EWM-Demo: Lagerplatzbestände'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZR_EWM_STOCK
  as select from zewm_stock as stock
  
  association [0..1] to ZI_EWM_BIN as _Bin
    on  $projection.WarehouseID = _Bin.WarehouseID
    and $projection.BinID       = _Bin.BinID

{
  key stock.warehouse_id          as WarehouseID,
  key stock.bin_id                as BinID,
  key stock.product_id            as ProductID,

      stock.base_uom              as BaseUom,
      @Semantics.quantity.unitOfMeasure: 'BaseUom'
      stock.on_hand_qty           as OnHandQty,
      @Semantics.quantity.unitOfMeasure: 'BaseUom'
      stock.reserved_qty          as ReservedQty,
      stock.allocation_blocked    as AllocationBlocked,

      @Semantics.quantity.unitOfMeasure: 'BaseUom'
      cast( case
              when stock.allocation_blocked = 'X' then 0
              else get_numeric_value( stock.on_hand_qty )
                 - get_numeric_value( stock.reserved_qty )
            end as abap.dec(13,3) ) as AvailableQty,

      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      stock.local_last_changed_at as LocalLastChangedAt,

      _Bin
}
