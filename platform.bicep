param location string

resource network 'Microsoft.Network/virtualNetworks@2024-05-01' = {
  name: 'platform-vnet'
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.20.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'shared'
        properties: {
          addressPrefix: '10.20.1.0/24'
        }
      }
    ]
  }
}
