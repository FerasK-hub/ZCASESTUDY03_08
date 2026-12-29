@EndUserText.label: 'Integrationsmonitor - Verarbeitungsergebnis'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_BTP_Result
  as select from zbtp_result
  association to parent ZI_BTP_Message as _Message
    on  $projection.SourceSystem      = _Message.SourceSystem
    and $projection.ExternalMessageID = _Message.ExternalMessageID
{
  key source_system       as SourceSystem,
  key external_message_id as ExternalMessageID,
      delivery_ref        as DeliveryRef,
      material_id         as MaterialID,

      @EndUserText.label: 'Menge in Stück'
      quantity_in_pieces  as QuantityInPieces,

      processed_at        as ProcessedAt,
      _Message
}
