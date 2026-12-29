@EndUserText.label: 'Integrationsmonitor - Eingangsquittung'
define abstract entity ZA_BTP_ReceiveResult
{
  SourceSystem      : abap.char(12);
  ExternalMessageID : abap.char(40);
  ReceiptCode       : abap.char(12);
}
