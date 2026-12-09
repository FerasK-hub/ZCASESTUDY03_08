@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Zusaetzliche Kundenkontakte'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.supportedCapabilities: [#UI_PROVIDER_PROJECTION_SOURCE]
define view entity ZCS08R_CONTACTS
  as select from zcs08_contacts

  association to parent ZCS08R_CUSTOMERS as _Customer
    on $projection.Customerid = _Customer.Customerid

{
  key customerid                  as Customerid,
  key contactid                   as Contactid,
      contact_type                as ContactType,
      contact_value               as ContactValue,
 
      _Customer
}
