CLASS zcl_qm_inspection_demo DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
ENDCLASS.

CLASS zcl_qm_inspection_demo IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    DATA last_changed_at TYPE abp_locinst_lastchange_tstmpl.
    GET TIME STAMP FIELD last_changed_at.

    DATA(previous_measurement) = utclong_add( val = utclong_current( ) days = -7 ).
    DATA(previous_decision) = utclong_add( val = previous_measurement hours = 2 ).
    DATA demo_rows TYPE STANDARD TABLE OF zqm_charge WITH EMPTY KEY.

    demo_rows = VALUE #(
      ( charge_id = '00000000000000000000000000000017' charge_no = 'WE-0017'
        supplier = 'L-100' material = 'M-10' characteristic = 'Durchmesser'
        lower_limit = '9.800' upper_limit = '10.200' measure_unit = 'MM'
        measured_value = '10.280' status = 'Freigegeben' deviation = 'Obergrenze'
        measured_by = 'QM_DEMO' measured_at = previous_measurement
        decision_reason = 'Für den vorgesehenen Einsatz zugelassen.'
        decided_by = 'QM_DEMO' decided_at = previous_decision
        last_changed_at = last_changed_at )
      ( charge_id = '00000000000000000000000000000042' charge_no = 'WE-0042'
        supplier = 'L-100' material = 'M-10' characteristic = 'Durchmesser'
        lower_limit = '9.800' upper_limit = '10.200' measure_unit = 'MM'
        status = 'Offen' last_changed_at = last_changed_at )
      ( charge_id = '00000000000000000000000000000043' charge_no = 'WE-0043'
        supplier = 'L-100' material = 'M-10' characteristic = 'Durchmesser'
        lower_limit = '9.800' upper_limit = '10.200' measure_unit = 'MM'
        status = 'Offen' last_changed_at = last_changed_at )
      ( charge_id = '00000000000000000000000000000044' charge_no = 'WE-0044'
        supplier = 'L-200' material = 'M-10' characteristic = 'Durchmesser'
        lower_limit = '9.800' upper_limit = '10.200' measure_unit = 'MM'
        status = 'Offen' last_changed_at = last_changed_at )
      ( charge_id = '00000000000000000000000000000045' charge_no = 'WE-0045'
        supplier = 'L-100' material = 'M-10' characteristic = 'Durchmesser'
        lower_limit = '9.800' upper_limit = '10.200' measure_unit = 'MM'
        status = 'Offen' last_changed_at = last_changed_at ) ).

    INSERT zqm_charge FROM TABLE @demo_rows ACCEPTING DUPLICATE KEYS.
    DATA(inserted_rows) = sy-dbcnt.
    COMMIT WORK.
    out->write( |Neue Demo-Chargen: { inserted_rows }| ).
  ENDMETHOD.
ENDCLASS.

