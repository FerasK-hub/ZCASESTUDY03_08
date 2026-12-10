extend view entity ZC_CS08R_CUSTOMERS with
{

  @Consumption.valueHelpDefinition: [{
    entity: {
      name: 'ZCS08VH_VIP',
      element: 'Vip'
    },
    useForValidation: true
  }]
  ZCS08R_CUSTOMERS.ZZVip as ZZVip
}
