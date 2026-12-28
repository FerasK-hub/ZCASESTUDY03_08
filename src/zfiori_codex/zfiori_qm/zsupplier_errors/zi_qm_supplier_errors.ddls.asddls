@EndUserText.label: 'Wiederkehrende Lieferantenabweichungen'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZI_QM_Supplier_Errors
  as select from ZI_QM_Charge as charge
{
  key charge.Supplier,
  key charge.Material,
  key charge.Characteristic,
  key charge.MeasureUnit,
      @UI.fieldGroup: [{ qualifier: 'RecurringError', position: 10 }]
  key charge.Deviation,
      @EndUserText.label: 'Anzahl Abweichungen'
      @UI.fieldGroup: [{ qualifier: 'RecurringError', position: 20 }]
      count(*) as DeviationCount
}
where charge.Deviation = 'Untergrenze'
   or charge.Deviation = 'Obergrenze'
group by
  charge.Supplier,
  charge.Material,
  charge.Characteristic,
  charge.MeasureUnit,
  charge.Deviation
having count(*) >= 2
