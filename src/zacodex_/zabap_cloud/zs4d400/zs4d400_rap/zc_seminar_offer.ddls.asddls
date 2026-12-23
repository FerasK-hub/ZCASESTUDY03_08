@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@EndUserText: {
  label: '###GENERATED Core Data Service Entity'
}
@ObjectModel: {
  sapObjectNodeType.name: 'ZSEMINAR_OFFER'
}
@AccessControl.authorizationCheck: #NOT_REQUIRED
define root view entity ZC_SEMINAR_OFFER
  provider contract transactional_query
  as projection on ZR_SEMINAR_OFFER
  association [1..1] to ZR_SEMINAR_OFFER as _BaseEntity on $projection.UUID = _BaseEntity.UUID
{
  key UUID,
  OfferID,
  Description,
  Duration,
  MaxParticipants,
  @Semantics: {
    amount.currencyCode: 'CurrencyCode'
  }
  DailyPrice,
  @Consumption: {
    valueHelpDefinition: [ {
      entity.element: 'Currency', 
      entity.name: 'I_CurrencyStdVH', 
      useForValidation: true
    } ]
  }
  CurrencyCode,
  @Semantics: {
    user.createdBy: true
  }
  LocalCreatedBy,
  @Semantics: {
    systemDateTime.createdAt: true
  }
  LocalCreatedAt,
  @Semantics: {
    user.localInstanceLastChangedBy: true
  }
  LocalLastChangedBy,
  @Semantics: {
    systemDateTime.localInstanceLastChangedAt: true
  }
  LocalLastChangedAt,
  @Semantics: {
    systemDateTime.lastChangedAt: true
  }
  LastChangedAt,
  _BaseEntity
}
