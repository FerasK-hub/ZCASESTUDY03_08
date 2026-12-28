@EndUserText.label: 'Mobile Kommissionierung: Bedarfe'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define root view entity ZC_EWM_PICK_DEMAND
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

      _Tasks : redirected to composition child ZC_EWM_PICK_TASK
}
