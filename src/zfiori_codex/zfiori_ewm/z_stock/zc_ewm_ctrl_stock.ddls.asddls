@EndUserText.label: 'Lagerleitstand: Lagerplatzbestände'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define root view entity ZC_EWM_CTRL_STOCK
  provider contract transactional_query
  as projection on ZR_EWM_STOCK
{
  key WarehouseID,
  key BinID,
  key ProductID,
      _Bin.Description as BinDescription,
      BaseUom,
      OnHandQty,
      ReservedQty,
      AvailableQty,
      AllocationBlocked,
      LocalLastChangedAt
}
