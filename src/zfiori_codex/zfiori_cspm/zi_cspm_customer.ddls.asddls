@EndUserText.label: 'Kundenstammdaten für Serviceaufträge'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZI_CSPM_Customer
  as select from zcspm_customer
{
  @ObjectModel.text.element: ['CustomerName']
  key customer_id   as CustomerId,

      customer_name as CustomerName,
      city          as City
}
