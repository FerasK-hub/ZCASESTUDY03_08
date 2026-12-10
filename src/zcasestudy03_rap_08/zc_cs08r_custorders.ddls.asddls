@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@EndUserText: {
  label: 'Kundenbestellungen'
}
@ObjectModel: {
  supportedCapabilities: [ #UI_PROVIDER_PROJECTION_SOURCE ]
}
@AccessControl.authorizationCheck: #MANDATORY
define view entity ZC_CS08R_CUSTORDERS
  as projection on ZCS08R_CUSTORDERS
  association [1..1] to ZCS08R_CUSTORDERS as _BaseEntity on  $projection.Customerid = _BaseEntity.Customerid
                                                         and $projection.Orderid    = _BaseEntity.Orderid
{
      @EndUserText: {
        label: 'Kunde',
        quickInfo: 'Datenelement Kunde'
      }
  key Customerid,
      @EndUserText: {
        label: 'Order',
        quickInfo: 'Order'
      }
  key Orderid,
      OrderDate,
      @Semantics: {
        amount.currencyCode: 'Currency'
      }
      OrderTotal,
      Discount,
      Info,
      @Consumption.valueHelpDefinition: [{
      entity: {
      name: 'ZCS08VH_ORDERSTATUS',
      element: 'Status'
      },
      qualifier: 'OrderStatusVH',
      useForValidation: true
      }]
      Status,
      @Semantics.currencyCode: true
      @Consumption.valueHelpDefinition: [ {
      entity: { name: 'I_Currency', element: 'Currency' },
      qualifier: 'SourceCurrencyVH',
      useForValidation: true
      } ]
      Currency,
      @EndUserText: {
        label: 'Angelegt von',
        quickInfo: 'Angelegt von Benutzer'
      }
      @Semantics: {
        user.createdBy: true
      }
      CreatedBy,
      @EndUserText: {
        label: 'Angelegt am',
        quickInfo: 'Anlegedatum/-uhrzeit'
      }
      @Semantics: {
        systemDateTime.createdAt: true
      }
      CreatedAt,
      @EndUserText: {
        label: 'Geändert von (lokal)',
        quickInfo: 'Letzte Änderung der lokalen Instanz durch Benutzer'
      }
      @Semantics: {
        user.localInstanceLastChangedBy: true
      }
      LocalLastChangedBy,
      @EndUserText: {
        label: 'Geändert am (lokal)',
        quickInfo: 'Datum und Uhrzeit der letzten Änderung der lokalen Instanz'
      }
      @Semantics: {
        systemDateTime.localInstanceLastChangedAt: true
      }
      LocalLastChangedAt,
      @EndUserText: {
        label: 'Geändert am',
        quickInfo: 'Datum und Uhrzeit der letzten Änderung'
      }
      @Semantics: {
        systemDateTime.lastChangedAt: true
      }
      LastChangedAt,
      _Customer : redirected to parent ZC_CS08R_CUSTOMERS,
      _Items    : redirected to composition child ZC_CS08R_ORDERITEMS,
      _BaseEntity
}
