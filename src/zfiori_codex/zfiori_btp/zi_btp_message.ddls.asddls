@EndUserText.label: 'Integrationsmonitor - Eingangsmeldung'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZI_BTP_Message
  as select from zbtp_msg
  composition [0..*] of ZI_BTP_MessageLog as _History
  composition [0..1] of ZI_BTP_Result     as _Result
{
  key source_system         as SourceSystem,
  key external_message_id   as ExternalMessageID,
      delivery_ref          as DeliveryRef,
      original_material_ref as OriginalMaterialRef,

      @EndUserText.label: 'Menge in Stück'
      quantity_in_pieces    as QuantityInPieces,

      @Semantics.systemDateTime.createdAt: true
      received_at           as ReceivedAt,

      corrected_material_id as CorrectedMaterialID,
      status                as Status,

      @Semantics.text: true
      case status
        when 'E' then 'Fehlerhaft'
        when 'R' then 'Bereit'
        when 'S' then 'Verarbeitet'
        else          'Unbekannt'
      end                   as StatusText,

      last_error_code        as LastErrorCode,
      last_event_no          as LastEventNo,

      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at  as LocalLastChangedAt,

      _History,
      _Result
}
