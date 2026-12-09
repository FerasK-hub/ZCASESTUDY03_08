@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@Endusertext: {
  Label: 'Zusaetzliche Kundenkontakte'
}
@Objectmodel: {
  Supportedcapabilities: [ #UI_PROVIDER_PROJECTION_SOURCE ]
}
@AccessControl.authorizationCheck: #MANDATORY
define view entity ZC_CS08R_CONTACTS
  as projection on ZCS08R_CONTACTS
  association [1..1] to ZCS08R_CONTACTS as _BaseEntity on $projection.CUSTOMERID = _BaseEntity.CUSTOMERID and $projection.CONTACTID = _BaseEntity.CONTACTID
{
  @Endusertext: {
    Label: 'Kunde', 
    Quickinfo: 'Datenelement Kunde'
  }
  key Customerid,
  key Contactid,
  ContactType,
  ContactValue,
  _Customer : redirected to parent ZC_CS08R_CUSTOMERS,
  _BaseEntity
}
