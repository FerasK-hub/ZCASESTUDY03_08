@EndUserText.label: 'Integrationsmonitor - Eingangsdaten'
define abstract entity ZA_BTP_ReceiveInput
{
  SourceSystem        : abap.sstring(255);
  ExternalMessageID   : abap.sstring(255);
  DeliveryRef         : abap.sstring(255);
  OriginalMaterialRef : abap.sstring(255);
  QuantityInPieces    : abap.int4;
}
