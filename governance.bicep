param policyDefinitionId string

resource assignment 'Microsoft.Authorization/policyAssignments@2024-04-01' = {
  name: 'deny-public-blob'
  properties: {
    displayName: 'Deny anonymous blob access in the lab workload group'
    policyDefinitionId: policyDefinitionId
    enforcementMode: 'Default'
  }
}
