@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@Endusertext: {
  Label: 'Kundenbestellungen'
}
@Objectmodel: {
  Supportedcapabilities: [ #UI_PROVIDER_PROJECTION_SOURCE ]
}
@AccessControl.authorizationCheck: #MANDATORY
define view entity ZC_CS08R_CUSTORDERS
  as projection on ZCS08R_CUSTORDERS
  association [1..1] to ZCS08R_CUSTORDERS as _BaseEntity on $projection.CUSTOMERID = _BaseEntity.CUSTOMERID and $projection.ORDERID = _BaseEntity.ORDERID
{
  @Endusertext: {
    Label: 'Kunde', 
    Quickinfo: 'Datenelement Kunde'
  }
  key Customerid,
  @Endusertext: {
    Label: 'Order', 
    Quickinfo: 'Order'
  }
  key Orderid,
  OrderDate,
  @Semantics: {
    Amount.Currencycode: 'Currency'
  }
  OrderTotal,
  Discount,
  Info,
  Status,
  @Semantics.currencyCode: true
  Currency,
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
  _Customer : redirected to parent ZC_CS08R_CUSTOMERS,
  _Items : redirected to composition child ZC_CS08R_ORDERITEMS,
  _BaseEntity
}
