@EndUserText.label: 'PPM Tagesplan fuer Auftragsplanung'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define root view entity ZC_PPM_DispatchPlan
  provider contract transactional_query
  as projection on ZI_PPM_Plan
{
  key PlanDate,
      PlanTimeZone,
      ShiftStart,
      ShiftEnd,

      _Orders  : redirected to composition child ZC_PPM_DispatchOrder,
      _Outages : redirected to composition child ZC_PPM_DispatchOutage
}
