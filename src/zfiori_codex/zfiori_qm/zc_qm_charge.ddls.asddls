@EndUserText.label: 'Prüfplatz Wareneingang'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define root view entity ZC_QM_Charge
  provider contract transactional_query
  as projection on ZI_QM_Charge
  association [0..*] to ZC_QM_History as _EarlierDeviations
    on $projection.ChargeId = _EarlierDeviations.CurrentChargeId
{
  key ChargeId,
      ChargeNo,
      Supplier,
      Material,
      Characteristic,
      @Semantics.quantity.unitOfMeasure: 'MeasureUnit'
      LowerLimit,
      @Semantics.quantity.unitOfMeasure: 'MeasureUnit'
      UpperLimit,
      MeasureUnit,
      @Semantics.quantity.unitOfMeasure: 'MeasureUnit'
      MeasuredValue,
      Status,
      Deviation,
      MeasuredBy,
      MeasuredAt,
      DecisionReason,
      DecidedBy,
      DecidedAt,
      LastChangedAt,
      _EarlierDeviations
}
