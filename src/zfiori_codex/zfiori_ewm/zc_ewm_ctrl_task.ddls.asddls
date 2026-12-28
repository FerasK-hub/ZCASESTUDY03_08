@EndUserText.label: 'Lagerleitstand: Quell- und Folgeaufgaben'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZC_EWM_CTRL_TASK
  as projection on ZR_EWM_TASK
{
  key DemandUUID,
  key TaskNo,
      SourceBinID,
      BaseUom,
      PlannedQty,
      ConfirmedQty,
      Status,
      ConfirmedBy,
      ConfirmedAt,
      LocalLastChangedAt,

      _Demand : redirected to parent ZC_EWM_CTRL_DEMAND
}
