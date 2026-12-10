@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@EndUserText: {
  label: 'Kunden mit Kontakten und Bestellungen'
}
@ObjectModel: {
  supportedCapabilities: [ #UI_PROVIDER_PROJECTION_SOURCE ]
}
@AccessControl.authorizationCheck: #CHECK
define root view entity ZC_CS08R_CUSTOMERS
  provider contract transactional_query
  as projection on ZCS08R_CUSTOMERS
  association [1..1] to ZCS08R_CUSTOMERS as _BaseEntity on $projection.Customerid = _BaseEntity.Customerid
{
          @EndUserText: {
            label: 'Kunde',
            quickInfo: 'Datenelement Kunde'
          }
  key     Customerid,
          Salutation,
          LastName,
          FirstName,
          Company,
          Street,
          City,
          Country,
          @Consumption.valueHelpDefinition: [ {
            entity: {
              name: 'ZCS08VH_POSTCODE',
              element: 'Postcode'
            },
            qualifier: 'PostcodeVH',
            useForValidation: true,
            additionalBinding: [ {
              localElement: 'Country',
              element: 'Country',
              usage: #RESULT
            } ]
          } ]
          Postcode,
          AccLock,
          LastDate,
          @Semantics: {
            amount.currencyCode: 'Currency'
          }
          SalesVolume,
          @Semantics: {
            amount.currencyCode: 'CurrencyTarget'
          }
          SalesVolumeTarget,
          ChangeRateDate,
          Fax,
          Phone,
          Email,
          Url,
          @Semantics.currencyCode: true
          @Consumption.valueHelpDefinition: [ {
          entity: { name: 'I_Currency', element: 'Currency' },
          qualifier: 'SourceCurrencyVH',
          useForValidation: true
          } ]
          Currency,
          @Semantics.currencyCode: true
          @Consumption.valueHelpDefinition: [ {
          entity: { name: 'I_Currency', element: 'Currency' },
          qualifier: 'TargetCurrencyVH',
          useForValidation: true
          } ]
          CurrencyTarget,
          @Consumption.valueHelpDefinition: [{
          entity: {
          name: 'I_Language',
          element: 'Language'
          },
          qualifier: 'LanguageVH',
          useForValidation: true
          }]
          Language,
          Weblogin,
          Webpw,
          Memo,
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

          @EndUserText.label: 'Anzahl Bestellungen'
          @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_CS08_ORDER_COUNT'
  virtual OrderCount : abap.int4,


          _Contacts : redirected to composition child ZC_CS08R_CONTACTS,
          _Orders   : redirected to composition child ZC_CS08R_CUSTORDERS,
          _BaseEntity
}
