@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Bestellstatus-Auswahl'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.resultSet.sizeCategory: #XS

define view entity ZCS08VH_ORDERSTATUS
  as select from    zcs08_ordstatus as ValueList
    left outer join zcs08_ordst_txt as LanguageText on  LanguageText.status   = ValueList.status
                                                    and LanguageText.language = $session.system_language
{
      @EndUserText.label: 'Bestellstatus'
      @ObjectModel.text.element: ['StatusText']
      @UI.textArrangement: #TEXT_ONLY
  key ValueList.status                                            as Status,

      @EndUserText.label: 'Bezeichnung'
      @Semantics.text: true
      coalesce( LanguageText.status_text, ValueList.status_text ) as StatusText
}
