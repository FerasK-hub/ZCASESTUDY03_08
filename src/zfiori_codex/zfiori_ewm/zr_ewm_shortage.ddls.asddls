@EndUserText.label: 'EWM-Demo: Fehlmengenfälle'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
define view entity ZR_EWM_SHORTAGE
  as select from zewm_shortage as shortage
 
  association to parent ZR_EWM_DEMAND as _Demand
    on $projection.DemandUUID = _Demand.DemandUUID
  association [0..1] to ZR_EWM_TASK as _SourceTask
    on  $projection.DemandUUID   = _SourceTask.DemandUUID
    and $projection.SourceTaskNo = _SourceTask.TaskNo
  association [0..1] to ZR_EWM_TASK as _FollowUpTask
    on  $projection.DemandUUID     = _FollowUpTask.DemandUUID
    and $projection.FollowUpTaskNo = _FollowUpTask.TaskNo

{
  key shortage.demand_uuid           as DemandUUID,
  key shortage.source_task_no        as SourceTaskNo,
      shortage.base_uom              as BaseUom,

      @Semantics.quantity.unitOfMeasure: 'BaseUom'
      shortage.shortage_qty          as ShortageQty,
      shortage.reason_code           as ReasonCode,
      shortage.status                as Status,
      shortage.followup_task_no      as FollowUpTaskNo,
      shortage.assigned_by           as AssignedBy,
      shortage.assigned_at           as AssignedAt,

      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      shortage.local_last_changed_at as LocalLastChangedAt,

      _Demand,
      _SourceTask,
      _FollowUpTask
}
