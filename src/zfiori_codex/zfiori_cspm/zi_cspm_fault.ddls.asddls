@EndUserText.label: 'Störungsarten für Serviceaufträge'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZI_CSPM_Fault
  as select from zcspm_fault
{
  @ObjectModel.text.element: ['FaultTypeName']
  key fault_type_id   as FaultTypeId,

      fault_type_name as FaultTypeName
}
