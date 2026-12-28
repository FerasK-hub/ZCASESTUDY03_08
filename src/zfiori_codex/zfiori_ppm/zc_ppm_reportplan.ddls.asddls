@EndUserText.label: 'PPM Tagesplan fuer Maschinenmeldungen'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define root view entity ZC_PPM_ReportPlan
  provider contract transactional_query
  as projection on ZI_PPM_Plan

  association [0..*] to ZI_PPM_OutageImpact as _PlanAffectedOrders
    on $projection.PlanDate = _PlanAffectedOrders.PlanDate
{
  key PlanDate,
      PlanTimeZone,
      ShiftStart,
      ShiftEnd,

      _Outages : redirected to composition child ZC_PPM_ReportOutage,
      _PlanAffectedOrders
}
