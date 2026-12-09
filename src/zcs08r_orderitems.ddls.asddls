@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Positionen einer Kundenbestellung'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.supportedCapabilities: [#UI_PROVIDER_PROJECTION_SOURCE]
define view entity ZCS08R_ORDERITEMS
  as select from zcs08_orderitems
 
  association to parent ZCS08R_CUSTORDERS as _Order
    on  $projection.Customerid = _Order.Customerid
    and $projection.Orderid    = _Order.Orderid

  // Direkter Zugriff auf den Root fuer spaetere RAP-Sperren/Berechtigungen.
  // Der Kompositions-Parent bleibt _Order.
  association [1..1] to ZCS08R_CUSTOMERS as _Customer
    on $projection.Customerid = _Customer.Customerid

{
  key customerid                  as Customerid,
  key orderid                     as Orderid,
  key orderitem                   as Orderitem,
      itemid                      as Itemid,
      itemdescription             as Itemdescription,
      @Semantics.quantity.unitOfMeasure: 'Unit'
      quantity                    as Quantity,
      unit                        as Unit,
      @Semantics.amount.currencyCode: 'Currency'
      price                       as Price,
      item_total                  as ItemTotal,
      currency                    as Currency,
      info                        as Info,
      @Semantics.user.createdBy: true
      created_by                  as CreatedBy,
      @Semantics.systemDateTime.createdAt: true
      created_at                  as CreatedAt,
      @Semantics.user.localInstanceLastChangedBy: true
      local_last_changed_by       as LocalLastChangedBy,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at       as LocalLastChangedAt,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at             as LastChangedAt,
   
      _Order,
      _Customer
}
