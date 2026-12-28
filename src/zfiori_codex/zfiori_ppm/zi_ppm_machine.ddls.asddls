@EndUserText.label: 'PPM Maschinen'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZI_PPM_Machine
  as select from zppm_machine
{
  key machine_id      as MachineID,
      machine_name    as MachineName,
      capability_code as CapabilityCode,
      is_active       as IsActive
}
