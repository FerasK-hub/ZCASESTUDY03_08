@EndUserText.label: 'Techniker für Serviceaufträge'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZI_CSPM_Tech
  as select from zcspm_tech
{
  @ObjectModel.text.element: ['TechnicianName']
  key technician_id   as TechnicianId,

      technician_name as TechnicianName,
      sap_user        as SapUser,
      is_active       as IsActive
}
