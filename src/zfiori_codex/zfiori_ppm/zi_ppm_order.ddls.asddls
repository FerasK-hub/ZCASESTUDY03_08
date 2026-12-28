@EndUserText.label: 'PPM Fertigungsauftrag'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZI_PPM_Order
  as select from zppm_order

  association to parent ZI_PPM_Plan as _Plan
    on $projection.PlanDate = _Plan.PlanDate

  association [0..1] to ZI_PPM_Machine as _OriginalMachine
    on $projection.OriginalMachineID = _OriginalMachine.MachineID

  association [0..1] to ZI_PPM_Machine as _PlannedMachine
    on $projection.PlannedMachineID = _PlannedMachine.MachineID

  association [0..*] to ZI_PPM_OutageImpact as _OutageImpacts
    on  $projection.PlanDate  = _OutageImpacts.PlanDate
    and $projection.OrderUUID = _OutageImpacts.OrderUUID
{
  key plan_date             as PlanDate,
  key order_uuid            as OrderUUID,
      order_no              as OrderNo,
      priority              as Priority,
      required_capability   as RequiredCapability,
      duration_min          as DurationMin,
      due_at                as DueAt,
      original_machine_id   as OriginalMachineID,
      original_start_at     as OriginalStartAt,
      original_end_at       as OriginalEndAt,
      planned_machine_id    as PlannedMachineID,
      planned_start_at      as PlannedStartAt,
      planned_end_at        as PlannedEndAt,

      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,

      _Plan,
      _OriginalMachine,
      _PlannedMachine,
      _OutageImpacts
}
