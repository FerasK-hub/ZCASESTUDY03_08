@EndUserText.label: 'Historie der Ausbauzählerstände'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZI_ISUReadingHistory
  as select from zisu_clhist
  association to parent ZI_ISUClarificationCase as _Case
    on $projection.CaseUUID = _Case.CaseUUID
{
  key history_uuid         as HistoryUUID,
      case_uuid            as CaseUUID,
      old_reading_recorded as OldReadingRecorded,
      old_reading          as OldReading,
      new_reading          as NewReading,

      @EndUserText.label: 'Altwert'
      case old_reading_recorded
        when 'X' then replace( cast( old_reading as abap.char(24) ), '.', ',' )
        else 'Kein bisheriger Wert'
      end as OldReadingText,

      @EndUserText.label: 'Vorgang'
      case old_reading_recorded
        when 'X' then 'Korrektur'
        else 'Ersterfassung'
      end as ChangeTypeText,

      @EndUserText.label: 'Zeitpunkt'
      @Semantics.systemDateTime.createdAt: true
      changed_at as ChangedAt,

      @EndUserText.label: 'Geändert von'
      @Semantics.user.createdBy: true
      changed_by as ChangedBy,

      _Case
}
