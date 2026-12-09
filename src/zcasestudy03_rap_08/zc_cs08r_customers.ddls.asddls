@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@Endusertext: {
  Label: 'Kunden mit Kontakten und Bestellungen'
}
@Objectmodel: {
  Supportedcapabilities: [ #UI_PROVIDER_PROJECTION_SOURCE ]
}
@AccessControl.authorizationCheck: #MANDATORY
define root view entity ZC_CS08R_CUSTOMERS
  provider contract TRANSACTIONAL_QUERY
  as projection on ZCS08R_CUSTOMERS
  association [1..1] to ZCS08R_CUSTOMERS as _BaseEntity on $projection.CUSTOMERID = _BaseEntity.CUSTOMERID
{
  @Endusertext: {
    Label: 'Kunde', 
    Quickinfo: 'Datenelement Kunde'
  }
  key Customerid,
  Salutation,
  LastName,
  FirstName,
  Company,
  Street,
  City,
  Country,
  Postcode,
  AccLock,
  LastDate,
  @Semantics: {
    Amount.Currencycode: 'Currency'
  }
  SalesVolume,
  @Semantics: {
    Amount.Currencycode: 'CurrencyTarget'
  }
  SalesVolumeTarget,
  ChangeRateDate,
  Fax,
  Phone,
  Email,
  Url,
  @Semantics.currencyCode: true
  Currency,
  @Semantics.currencyCode: true
  CurrencyTarget,
  Language,
  Weblogin,
  Webpw,
  Memo,
  @Endusertext: {
    Label: 'Angelegt von', 
    Quickinfo: 'Angelegt von Benutzer'
  }
  @Semantics: {
    User.Createdby: true
  }
  CreatedBy,
  @Endusertext: {
    Label: 'Angelegt am', 
    Quickinfo: 'Anlegedatum/-uhrzeit'
  }
  @Semantics: {
    Systemdatetime.Createdat: true
  }
  CreatedAt,
  @Endusertext: {
    Label: 'Geändert von (lokal)', 
    Quickinfo: 'Letzte Änderung der lokalen Instanz durch Benutzer'
  }
  @Semantics: {
    User.Localinstancelastchangedby: true
  }
  LocalLastChangedBy,
  @Endusertext: {
    Label: 'Geändert am (lokal)', 
    Quickinfo: 'Datum und Uhrzeit der letzten Änderung der lokalen Instanz'
  }
  @Semantics: {
    Systemdatetime.Localinstancelastchangedat: true
  }
  LocalLastChangedAt,
  @Endusertext: {
    Label: 'Geändert am', 
    Quickinfo: 'Datum und Uhrzeit der letzten Änderung'
  }
  @Semantics: {
    Systemdatetime.Lastchangedat: true
  }
  LastChangedAt,
  _Contacts : redirected to composition child ZC_CS08R_CONTACTS,
  _Orders : redirected to composition child ZC_CS08R_CUSTORDERS,
  _BaseEntity
}
