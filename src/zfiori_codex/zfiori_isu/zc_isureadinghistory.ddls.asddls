@EndUserText.label: 'Änderungshistorie'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZC_ISUReadingHistory
  as projection on ZI_ISUReadingHistory
{
  key HistoryUUID,
      CaseUUID,
      ChangedAt,
      ChangedBy,
      ChangeTypeText,
      OldReadingText,
      NewReading,
      _Case : redirected to parent ZC_ISUClarificationCase
}
