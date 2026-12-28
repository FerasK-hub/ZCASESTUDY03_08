@EndUserText.label: 'EWM-Demo: Lagerplätze'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.ignorePropagatedAnnotations: true
define view entity ZI_EWM_BIN
  as select from zewm_bin as bin
{
  key bin.warehouse_id as WarehouseID,
  key bin.bin_id       as BinID,
      bin.description  as Description
}
