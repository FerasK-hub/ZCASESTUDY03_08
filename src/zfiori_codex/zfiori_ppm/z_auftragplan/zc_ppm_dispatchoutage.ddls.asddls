@EndUserText.label: 'PPM Ausfallfenster fuer Auftragsplanung'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZC_PPM_DispatchOutage
  as projection on ZI_PPM_Outage
{
  key PlanDate,
  key OutageUUID,
      MachineID,
      OutageStartAt,
      OutageEndAt,
      Reason,

      _Plan : redirected to parent ZC_PPM_DispatchPlan,
      _Machine,
      _AffectedOrders
}
