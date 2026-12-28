@EndUserText.label: 'Lagerleitstand: Bedarfe'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define root view entity ZC_EWM_CTRL_DEMAND
  provider contract transactional_query
  as projection on ZR_EWM_DEMAND
{
  key DemandUUID,
      WarehouseID,
      ProductID,
      BaseUom,
      RequestedQty,
      Status,
      LocalLastChangedAt,

      _Tasks     : redirected to composition child ZC_EWM_CTRL_TASK,
      _Shortages : redirected to composition child ZC_EWM_CTRL_SHORTAGE,
      _Stocks    : redirected to ZC_EWM_CTRL_STOCK
}
