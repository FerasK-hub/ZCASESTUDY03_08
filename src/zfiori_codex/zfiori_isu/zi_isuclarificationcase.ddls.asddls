@EndUserText.label: 'Klärfälle beim Zählerwechsel'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define root view entity ZI_ISUClarificationCase
  as select from zisu_clcase
{
  key case_uuid        as CaseUUID,
      case_number      as CaseNumber,
      metering_point   as MeteringPoint,
      exchange_date    as ExchangeDate,
      removed_meter    as RemovedMeter,
      installed_meter  as InstalledMeter,
      removal_reading  as RemovalReading,
      reading_recorded as ReadingRecorded,
      case_status      as CaseStatus,

      @EndUserText.label: 'Klärgrund'
      cast(
        case
          when reading_recorded = 'X' then ' '
          else 'Ausbauzählerstand fehlt'
        end as abap.char(40)
      ) as ClarificationReason,

      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      last_changed_at  as LocalLastChangedAt
}
