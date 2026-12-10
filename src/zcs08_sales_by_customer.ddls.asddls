@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Umsatzauswertung pro Kunde'

define view entity ZCS08_SALES_BY_CUSTOMER
  as select from zcs08_custorders
{
  key customerid         as Customerid,
  key currency           as Currency,

      @EndUserText.label: 'Gesamtbestellbetrag'
      @Semantics.amount.currencyCode: 'Currency'
      sum( order_total ) as TotalSales,

      @EndUserText.label: 'Größter Bestellbetrag'
      @Semantics.amount.currencyCode: 'Currency'
      max( order_total ) as MaxOrderTotal,

      @EndUserText.label: 'Anzahl Bestellungen'
      count(*)           as OrderCount
}
group by
  customerid,
  currency
