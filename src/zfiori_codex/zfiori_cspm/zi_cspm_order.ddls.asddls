@EndUserText.label: 'Serviceaufträge für Kundenanlagen'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define root view entity ZI_CSPM_Order
  as select from zcspm_order as ServiceOrder

  association [1..1] to ZI_CSPM_Asset as _Asset
    on $projection.AssetId = _Asset.AssetId

  association [1..1] to ZI_CSPM_Fault as _Fault
    on $projection.FaultTypeId = _Fault.FaultTypeId

  association [0..1] to ZI_CSPM_Tech as _Technician
    on $projection.TechnicianId = _Technician.TechnicianId
{
  key ServiceOrder.order_uuid            as OrderUUID,

  @ObjectModel.foreignKey.association: '_Asset'
      ServiceOrder.asset_id              as AssetId,

  @ObjectModel.foreignKey.association: '_Fault'
      ServiceOrder.fault_type_id         as FaultTypeId,

  @ObjectModel.foreignKey.association: '_Technician'
      ServiceOrder.technician_id         as TechnicianId,

      _Technician.SapUser                as TechnicianUser,
      ServiceOrder.short_text            as ShortText,
      ServiceOrder.fault_details         as FaultDetails,
      ServiceOrder.status                as Status,
      ServiceOrder.priority              as Priority,
      ServiceOrder.cause_text            as CauseText,
      ServiceOrder.measure_text          as MeasureText,

  @Semantics.systemDateTime.createdAt: true
      ServiceOrder.reported_at           as ReportedAt,

      ServiceOrder.assigned_at           as AssignedAt,
      ServiceOrder.started_at            as StartedAt,
      ServiceOrder.completed_at          as CompletedAt,

  @Semantics.user.createdBy: true
      ServiceOrder.created_by            as CreatedBy,

  @Semantics.user.localInstanceLastChangedBy: true
      ServiceOrder.local_last_changed_by as LocalLastChangedBy,

  @Semantics.systemDateTime.localInstanceLastChangedAt: true
      ServiceOrder.local_last_changed_at as LocalLastChangedAt,

      _Asset,
      _Fault,
      _Technician
}
