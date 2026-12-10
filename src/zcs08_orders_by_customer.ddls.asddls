@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Bestellungen eines Kunden'

define view entity ZCS08_ORDERS_BY_CUSTOMER
  with parameters
    p_customerid : abap.char(6)

  as select from zcs08_custorders
{
  key customerid  as Customerid,
  key orderid     as Orderid,

      order_date  as OrderDate,

      @Semantics.amount.currencyCode: 'Currency'
      order_total as OrderTotal,

      currency    as Currency,
      status      as Status
}
where
  customerid = $parameters.p_customerid
