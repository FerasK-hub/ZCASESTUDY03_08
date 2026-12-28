@EndUserText.label: 'Technische Kundenanlagen'
@AccessControl.authorizationCheck: #NOT_REQUIRED
define view entity ZI_CSPM_Asset
  as select from zcspm_asset as Asset
  association [1..1] to ZI_CSPM_Customer as _Customer
    on $projection.CustomerId = _Customer.CustomerId
{
  @ObjectModel.text.element: ['AssetName']
  key Asset.asset_id          as AssetId,

  @ObjectModel.foreignKey.association: '_Customer'
      Asset.customer_id       as CustomerId,

      Asset.asset_name        as AssetName,
      Asset.serial_number     as SerialNumber,
      Asset.installation_site as InstallationSite,

      _Customer
}
