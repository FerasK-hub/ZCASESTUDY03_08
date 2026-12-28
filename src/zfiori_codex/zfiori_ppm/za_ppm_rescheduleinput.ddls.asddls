@EndUserText.label: 'PPM Eingabe fuer Umplanung'
define abstract entity ZA_PPM_RescheduleInput
{
  TargetMachineID : abap.char(10);
  NewStartAt      : abap.utclong;
}
