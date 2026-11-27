param location string = resourceGroup().location

@minLength(3)
@maxLength(24)
param storageName string = 'alz${uniqueString(resourceGroup().id)}'

@description('Keep false for the lab workload. True is reserved for a future policy validation request.')
param allowBlobPublicAccess bool = false

resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageName
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    allowBlobPublicAccess: allowBlobPublicAccess
    allowSharedKeyAccess: false
    publicNetworkAccess: 'Disabled'
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
  }
}
