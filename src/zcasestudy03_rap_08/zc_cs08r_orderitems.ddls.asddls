@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@EndUserText: {
  label: 'Positionen einer Kundenbestellung'
}
@ObjectModel: {
  supportedCapabilities: [ #UI_PROVIDER_PROJECTION_SOURCE ]
}
@AccessControl.authorizationCheck: #MANDATORY
define view entity ZC_CS08R_ORDERITEMS
  as projection on ZCS08R_ORDERITEMS
  association [1..1] to ZCS08R_ORDERITEMS as _BaseEntity on  $projection.Customerid = _BaseEntity.Customerid
                                                         and $projection.Orderid    = _BaseEntity.Orderid
                                                         and $projection.Orderitem  = _BaseEntity.Orderitem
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
  key Orderitem,
      Itemid,
      Itemdescription,
      @Semantics: {
        quantity.unitOfMeasure: 'Unit'
      }
      Quantity,
      @Semantics.unitOfMeasure: true
      @Consumption.valueHelpDefinition: [ {
      entity: {
      name: 'I_UnitOfMeasure',
      element: 'UnitOfMeasure'
      },
      qualifier: 'UnitVH',
      useForValidation: true
      } ]
      Unit,
      @Semantics: {
        amount.currencyCode: 'Currency'
      }
      Price,
      ItemTotal,
      @Semantics.currencyCode: true
      @Consumption.valueHelpDefinition: [ {
      entity: { name: 'I_Currency', element: 'Currency' },
      qualifier: 'SourceCurrencyVH',
      useForValidation: true
      } ]
      Currency,
      Info,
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
      _Customer : redirected to ZC_CS08R_CUSTOMERS,
      _Order    : redirected to parent ZC_CS08R_CUSTORDERS,
      _BaseEntity
}
