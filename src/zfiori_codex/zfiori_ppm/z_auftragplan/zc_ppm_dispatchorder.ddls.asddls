@EndUserText.label: 'PPM Auftrag fuer Auftragsplanung'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZC_PPM_DispatchOrder
  as projection on ZI_PPM_Order
{
  key PlanDate,
  key OrderUUID,
      OrderNo,
      Priority,
      RequiredCapability,
      DurationMin,
      DueAt,
      OriginalMachineID,
      OriginalStartAt,
      OriginalEndAt,
      PlannedMachineID,
      PlannedStartAt,
      PlannedEndAt,
      LocalLastChangedAt,

      _Plan : redirected to parent ZC_PPM_DispatchPlan,
      _OriginalMachine,
      _PlannedMachine,
      _OutageImpacts
}
