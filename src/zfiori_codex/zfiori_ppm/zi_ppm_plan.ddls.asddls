@EndUserText.label: 'PPM Tagesplan'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define root view entity ZI_PPM_Plan
  as select from zppm_plan

  composition [0..*] of ZI_PPM_Order  as _Orders
  composition [0..*] of ZI_PPM_Outage as _Outages
{
  key plan_date   as PlanDate,
      time_zone   as PlanTimeZone,
      shift_start as ShiftStart,
      shift_end   as ShiftEnd,

      _Orders,
      _Outages
}
