@EndUserText.label: 'PPM Betroffene Auftraege je Stoerung'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZI_PPM_OutageImpact
  as select from zppm_outage as Outage
    inner join zppm_order as WorkOrder
      on  WorkOrder.plan_date          = Outage.plan_date
      and WorkOrder.planned_machine_id = Outage.machine_id
      and WorkOrder.planned_start_at   < Outage.outage_end_at
      and Outage.outage_start_at       < WorkOrder.planned_end_at
{
  key Outage.plan_date            as PlanDate,
  key Outage.outage_uuid          as OutageUUID,
  key WorkOrder.order_uuid        as OrderUUID,
      Outage.machine_id           as MachineID,
      WorkOrder.order_no          as OrderNo,
      WorkOrder.priority          as Priority,
      WorkOrder.planned_start_at  as PlannedStartAt,
      WorkOrder.planned_end_at    as PlannedEndAt,
      WorkOrder.due_at            as DueAt,

      case
        when WorkOrder.planned_start_at > Outage.outage_start_at
          then WorkOrder.planned_start_at
        else Outage.outage_start_at
      end                         as OverlapStartAt,

      case
        when WorkOrder.planned_end_at < Outage.outage_end_at
          then WorkOrder.planned_end_at
        else Outage.outage_end_at
      end                         as OverlapEndAt,

      division(
        utcl_seconds_between(
          $projection.OverlapStartAt,
          $projection.OverlapEndAt
        ),
        60,
        2
      )                           as OverlapMinutes
}
where Outage.outage_start_at < Outage.outage_end_at
  and WorkOrder.planned_start_at < WorkOrder.planned_end_at
