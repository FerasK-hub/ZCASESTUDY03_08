@EndUserText.label: 'Klärfallmonitor'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define root view entity ZC_ISUClarificationCase
  provider contract transactional_query
  as projection on ZI_ISUClarificationCase
{
  key CaseUUID,
      CaseNumber,
      MeteringPoint,
      ExchangeDate,
      RemovedMeter,
      InstalledMeter,
      RemovalReading,
      ReadingRecorded,
      CaseStatus,
      CaseStatusText,
      ClarificationReason,
      LocalLastChangedAt,
      
      _ReadingHistory : redirected to composition child ZC_ISUReadingHistory
}
