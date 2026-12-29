@EndUserText.label: 'Integrationsmonitor - Meldungshistorie'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_BTP_MessageLog
  as select from zbtp_msg_log
  association to parent ZI_BTP_Message as _Message
    on  $projection.SourceSystem      = _Message.SourceSystem
    and $projection.ExternalMessageID = _Message.ExternalMessageID
{
  key source_system       as SourceSystem,
  key external_message_id as ExternalMessageID,
  key event_no            as EventNo,
      event_type          as EventType,
      event_at            as EventAt,
      event_by            as EventBy,
      outcome             as Outcome,
      error_code          as ErrorCode,
      used_material_ref   as UsedMaterialRef,
      old_material_ref    as OldMaterialRef,
      new_material_ref    as NewMaterialRef,
      _Message
}
