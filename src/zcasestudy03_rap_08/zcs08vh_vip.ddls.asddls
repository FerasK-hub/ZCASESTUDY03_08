@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'VIP-Auswahl'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.resultSet.sizeCategory: #XS
define view entity ZCS08VH_VIP
  as select from I_Currency
{
      @EndUserText.label: 'VIP'
      @ObjectModel.text.element: ['VipText']
      @UI.textArrangement: #TEXT_ONLY
  key cast( 'X' as abap.char(1) ) as Vip,

      @EndUserText.label: 'Bezeichnung'
      @Semantics.text: true
      cast(
        case
          when $session.system_language = 'E' then 'Yes'
          else 'Ja'
        end as abap.char(4)
      )                           as VipText
}
where
  Currency = 'EUR'

union all

select from I_Currency
{
  key cast( ' ' as abap.char(1) ) as Vip,

      cast(
        case
          when $session.system_language = 'E' then 'No'
          else 'Nein'
        end as abap.char(4)
      )                           as VipText
}
where
  Currency = 'EUR'
