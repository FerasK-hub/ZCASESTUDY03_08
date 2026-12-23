@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
@EndUserText.label: 'Entwurfs-Query-Sicht f�r ZSEMINAR_OFFER_D'
define root view entity ZD_SEMINAR_OFFER
  as select from zseminar_offer_d
{
  key uuid                          as UUID,
      offerid                       as OfferID,
      description                   as Description,
      duration                      as Duration,
      maxparticipants               as MaxParticipants,
      dailyprice                    as DailyPrice,
      currencycode                  as CurrencyCode,
      localcreatedby                as LocalCreatedBy,
      localcreatedat                as LocalCreatedAt,
      locallastchangedby            as LocalLastChangedBy,
      locallastchangedat            as LocalLastChangedAt,
      lastchangedat                 as LastChangedAt,
      draftentitycreationdatetime   as draftentitycreationdatetime,
      draftentitylastchangedatetime as draftentitylastchangedatetime,
      draftadministrativedatauuid   as draftadministrativedatauuid,
      draftentityoperationcode      as draftentityoperationcode,
      hasactiveentity               as hasactiveentity,
      draftfieldchanges             as draftfieldchanges
}
