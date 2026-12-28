@EndUserText.label: 'PPM Vorschau einer Umplanung'
define abstract entity ZA_PPM_ReschedulePreview
{
  CanApply     : abap.char(1);
  NewEndAt     : abap.utclong;
  DelayMinutes : abap.dec(10,2);
  ConflictText : abap.char(200);
}
