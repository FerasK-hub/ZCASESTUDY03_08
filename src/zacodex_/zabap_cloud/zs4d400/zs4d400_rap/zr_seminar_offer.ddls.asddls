@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
@ObjectModel.sapObjectNodeType.name: 'ZSEMINAR_OFFER'
@EndUserText.label: '###GENERATED Core Data Service Entity'
define root view entity ZR_SEMINAR_OFFER
  as select from zseminar_offer
{
  key uuid as UUID,
  offer_id as OfferID,
  description as Description,
  duration as Duration,
  max_participants as MaxParticipants,
  @Semantics.amount.currencyCode: 'CurrencyCode'
  daily_price as DailyPrice,
  @Consumption.valueHelpDefinition: [ {
    entity.name: 'I_CurrencyStdVH', 
    entity.element: 'Currency', 
    useForValidation: true
  } ]
  currency_code as CurrencyCode,
  @Semantics.user.createdBy: true
  local_created_by as LocalCreatedBy,
  @Semantics.systemDateTime.createdAt: true
  local_created_at as LocalCreatedAt,
  @Semantics.user.localInstanceLastChangedBy: true
  local_last_changed_by as LocalLastChangedBy,
  @Semantics.systemDateTime.localInstanceLastChangedAt: true
  local_last_changed_at as LocalLastChangedAt,
  @Semantics.systemDateTime.lastChangedAt: true
  last_changed_at as LastChangedAt
}
