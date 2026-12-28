@EndUserText.label: 'PPM Eingabe fuer Stoerungsmeldung'
define abstract entity ZA_PPM_OutageInput
{
  MachineID     : abap.char(10);
  OutageStartAt : abap.utclong;
  OutageEndAt   : abap.utclong;
  Reason        : abap.char(120);
}
