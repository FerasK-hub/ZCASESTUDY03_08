@EndUserText.label: 'Servicehistorie je Kundenanlage'
@AccessControl.authorizationCheck: #NOT_REQUIRED
@Metadata.allowExtensions: true
define view entity ZI_CSPM_History
  as select from zcspm_order as CurrentOrder
    inner join zcspm_order as PriorOrder
      on PriorOrder.asset_id = CurrentOrder.asset_id
    left outer join ZI_CSPM_Fault as Fault
      on Fault.FaultTypeId = PriorOrder.fault_type_id
{
  key CurrentOrder.order_uuid as ContextOrderUUID,
  key PriorOrder.order_uuid   as HistoryOrderUUID,

      PriorOrder.asset_id     as AssetId,
      PriorOrder.fault_type_id as FaultTypeId,
      Fault.FaultTypeName     as FaultTypeName,
      PriorOrder.short_text   as ShortText,
      PriorOrder.reported_at  as ReportedAt,
      PriorOrder.completed_at as CompletedAt,
      PriorOrder.cause_text   as CauseText,
      PriorOrder.measure_text as MeasureText,

      case
        when PriorOrder.fault_type_id = CurrentOrder.fault_type_id
         and CurrentOrder.reported_at <= tstmpl_from_utcl(
               utcl_add_seconds(
                 tstmpl_to_utcl( PriorOrder.reported_at, 'NULL', 'NULL' ),
                 abap.int4'2592000'
               ),
               'NULL'
             )
        then 2
        else 0
      end                     as RepeatCriticality
}
where PriorOrder.status = 'A'
  and PriorOrder.reported_at > 0
  and PriorOrder.completed_at > 0
  and PriorOrder.reported_at < CurrentOrder.reported_at
  and PriorOrder.completed_at < CurrentOrder.reported_at
