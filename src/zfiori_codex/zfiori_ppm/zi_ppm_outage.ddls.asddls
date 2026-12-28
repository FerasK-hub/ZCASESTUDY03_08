@EndUserText.label: 'PPM Maschinenstoerung'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZI_PPM_Outage
  as select from zppm_outage

  association to parent ZI_PPM_Plan as _Plan
    on $projection.PlanDate = _Plan.PlanDate

  association [0..1] to ZI_PPM_Machine as _Machine
    on $projection.MachineID = _Machine.MachineID

  association [0..*] to ZI_PPM_OutageImpact as _AffectedOrders
    on  $projection.PlanDate   = _AffectedOrders.PlanDate
    and $projection.OutageUUID = _AffectedOrders.OutageUUID
{
  key plan_date       as PlanDate,
  key outage_uuid     as OutageUUID,
      machine_id      as MachineID,
      outage_start_at as OutageStartAt,
      outage_end_at   as OutageEndAt,
      reason          as Reason,

      @Semantics.systemDateTime.createdAt: true
      created_at      as CreatedAt,

      @Semantics.user.createdBy: true
      created_by      as CreatedBy,

      _Plan,
      _Machine,
      _AffectedOrders
}
