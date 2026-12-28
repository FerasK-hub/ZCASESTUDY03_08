@EndUserText.label: 'EWM-Demo: Kommissionieraufgaben'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
define view entity ZR_EWM_TASK
  as select from zewm_task as pick_task
  
  association to parent ZR_EWM_DEMAND as _Demand
    on $projection.DemandUUID = _Demand.DemandUUID

{
  key pick_task.demand_uuid           as DemandUUID,
  key pick_task.task_no               as TaskNo,
      pick_task.source_bin_id         as SourceBinID,
      pick_task.base_uom              as BaseUom,

      @Semantics.quantity.unitOfMeasure: 'BaseUom'
      pick_task.planned_qty           as PlannedQty,
      @Semantics.quantity.unitOfMeasure: 'BaseUom'
      pick_task.confirmed_qty         as ConfirmedQty,
      pick_task.status                as Status,
      pick_task.confirmed_by          as ConfirmedBy,
      pick_task.confirmed_at          as ConfirmedAt,

      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      pick_task.local_last_changed_at as LocalLastChangedAt,

      _Demand
}
