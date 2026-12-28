@EndUserText.label: 'Qualitätscockpit Wareneingang'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define root view entity ZC_QM_Cockpit
  provider contract transactional_query
  as projection on ZI_QM_Charge
  
  association [0..*] to ZC_QM_History as _EarlierDeviations
    on $projection.ChargeId = _EarlierDeviations.CurrentChargeId
  association [0..1] to ZI_QM_Supplier_Errors as _RecurringSupplierError
    on  $projection.Supplier       = _RecurringSupplierError.Supplier
    and $projection.Material       = _RecurringSupplierError.Material
    and $projection.Characteristic = _RecurringSupplierError.Characteristic
    and $projection.MeasureUnit    = _RecurringSupplierError.MeasureUnit
    and $projection.Deviation      = _RecurringSupplierError.Deviation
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
      @Consumption.filter.defaultValue: 'Gesperrt'
      Status,
      Deviation,
      MeasuredBy,
      MeasuredAt,
      DecisionReason,
      DecidedBy,
      DecidedAt,
      LastChangedAt,
      _EarlierDeviations,
      _RecurringSupplierError
}
