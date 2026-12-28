@EndUserText.label: 'Frühere Abweichungen beim Lieferanten'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZC_QM_History
  as select from ZI_QM_Charge as current_charge
    inner join ZI_QM_Charge as previous_charge
      on  previous_charge.Supplier       = current_charge.Supplier
      and previous_charge.Material       = current_charge.Material
      and previous_charge.Characteristic = current_charge.Characteristic
      and previous_charge.MeasureUnit    = current_charge.MeasureUnit
      and previous_charge.ChargeId      <> current_charge.ChargeId
      and ( previous_charge.MeasuredAt   < current_charge.MeasuredAt
         or current_charge.Status = 'Offen' )
{
  key current_charge.ChargeId       as CurrentChargeId,
  key previous_charge.ChargeId      as PreviousChargeId,

      @UI.lineItem: [{ position: 10 }]
      previous_charge.ChargeNo      as ChargeNo,
      @UI.lineItem: [{ position: 20 }]
      previous_charge.MeasuredAt    as MeasuredAt,
      @Semantics.quantity.unitOfMeasure: 'MeasureUnit'
      @UI.lineItem: [{ position: 30 }]
      previous_charge.MeasuredValue as MeasuredValue,
      @Semantics.quantity.unitOfMeasure: 'MeasureUnit'
      @UI.lineItem: [{ position: 40 }]
      previous_charge.LowerLimit    as LowerLimit,
      @Semantics.quantity.unitOfMeasure: 'MeasureUnit'
      @UI.lineItem: [{ position: 50 }]
      previous_charge.UpperLimit    as UpperLimit,
      previous_charge.MeasureUnit   as MeasureUnit,
      @UI.lineItem: [{ position: 60 }]
      previous_charge.Deviation     as Deviation,
      @UI.lineItem: [{ position: 70 }]
      previous_charge.Status        as Status,
      @UI.lineItem: [{ position: 80 }]
      previous_charge.DecisionReason as DecisionReason
}
where previous_charge.Deviation = 'Untergrenze'
   or previous_charge.Deviation = 'Obergrenze'
