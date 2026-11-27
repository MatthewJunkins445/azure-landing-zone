targetScope = 'subscription'

@description('Azure region for lab resources.')
param location string

@description('Prefix for dedicated lab resource groups and the policy definition.')
@minLength(3)
@maxLength(24)
param labName string = 'alz-lab'

resource platformGroup 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: '${labName}-platform'
  location: location
}

resource workloadGroup 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: '${labName}-workload'
  location: location
}

resource blobPolicy 'Microsoft.Authorization/policyDefinitions@2023-04-01' = {
  name: '${labName}-deny-public-blob'
  properties: {
    displayName: 'Deny storage accounts that permit anonymous blob access'
    policyType: 'Custom'
    mode: 'Indexed'
    policyRule: {
      if: {
        allOf: [
          {
            field: 'type'
            equals: 'Microsoft.Storage/storageAccounts'
          }
          {
            field: 'Microsoft.Storage/storageAccounts/allowBlobPublicAccess'
            notEquals: false
          }
        ]
      }
      then: {
        effect: 'deny'
      }
    }
  }
}

module platform 'platform.bicep' = {
  name: '${labName}-network'
  scope: platformGroup
  params: {
    location: location
  }
}

module governance 'governance.bicep' = {
  name: '${labName}-governance'
  scope: workloadGroup
  params: {
    policyDefinitionId: blobPolicy.id
  }
}
