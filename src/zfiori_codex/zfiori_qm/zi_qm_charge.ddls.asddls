@EndUserText.label: 'Wareneingangsprüfung'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@ObjectModel.supportedCapabilities: [#UI_PROVIDER_PROJECTION_SOURCE]
define root view entity ZI_QM_Charge as select from zqm_charge
{
  key charge_id       as ChargeId,
      @EndUserText.label: 'Charge'
      charge_no       as ChargeNo,
      @EndUserText.label: 'Lieferant'
      supplier        as Supplier,
      @EndUserText.label: 'Material'
      material        as Material,
      @EndUserText.label: 'Prüfmerkmal'
      characteristic  as Characteristic,

      @Semantics.quantity.unitOfMeasure: 'MeasureUnit'
      @EndUserText.label: 'Untergrenze'
      lower_limit     as LowerLimit,
      @Semantics.quantity.unitOfMeasure: 'MeasureUnit'
      @EndUserText.label: 'Obergrenze'
      upper_limit     as UpperLimit,
      measure_unit    as MeasureUnit,
      @Semantics.quantity.unitOfMeasure: 'MeasureUnit'
      @EndUserText.label: 'Messwert'
      measured_value  as MeasuredValue,

      @EndUserText.label: 'Status'
      status          as Status,
      @EndUserText.label: 'Abweichung'
      deviation       as Deviation,
      @EndUserText.label: 'Gemessen von'
      measured_by     as MeasuredBy,
      @EndUserText.label: 'Messzeitpunkt'
      measured_at     as MeasuredAt,
      @EndUserText.label: 'Begründung'
      decision_reason as DecisionReason,
      @EndUserText.label: 'Entschieden von'
      decided_by      as DecidedBy,
      @EndUserText.label: 'Entscheidungszeitpunkt'
      decided_at      as DecidedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      last_changed_at as LastChangedAt
}
