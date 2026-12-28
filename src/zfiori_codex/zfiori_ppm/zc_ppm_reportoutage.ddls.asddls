@EndUserText.label: 'PPM Maschinenmeldung'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZC_PPM_ReportOutage
  as projection on ZI_PPM_Outage
{
  key PlanDate,
  key OutageUUID,
      MachineID,
      OutageStartAt,
      OutageEndAt,
      Reason,
      CreatedAt,
      CreatedBy,

      _Plan : redirected to parent ZC_PPM_ReportPlan,
      _Machine,
      _AffectedOrders
}
