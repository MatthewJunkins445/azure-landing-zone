param([string]$BicepPath = 'bicep')

$ErrorActionPreference = 'Stop'

function Read-Template([string]$File) {
    $json = & $BicepPath build (Join-Path $PSScriptRoot $File) --stdout
    if ($LASTEXITCODE -ne 0) {
        throw "Bicep could not compile $File."
    }
    return ($json | ConvertFrom-Json)
}

$foundation = Read-Template 'main.bicep'
$workload = Read-Template 'workload.bicep'
$definition = $foundation.resources | Where-Object type -eq 'Microsoft.Authorization/policyDefinitions'
$assignmentDeployment = $foundation.resources | Where-Object {
    $_.type -eq 'Microsoft.Resources/deployments' -and
    $_.properties.template.resources.type -contains 'Microsoft.Authorization/policyAssignments'
}
$assignment = $assignmentDeployment.properties.template.resources |
    Where-Object type -eq 'Microsoft.Authorization/policyAssignments'
$storage = $workload.resources | Where-Object type -eq 'Microsoft.Storage/storageAccounts'
$blobCondition = $definition.properties.policyRule.if.allOf |
    Where-Object field -eq 'Microsoft.Storage/storageAccounts/allowBlobPublicAccess'

if ($definition.properties.policyRule.then.effect -ne 'deny' -or
    $blobCondition.notEquals -isnot [bool] -or $blobCondition.notEquals) {
    throw 'Expected a deny policy requiring anonymous blob access to be disabled.'
}
$expectedScope = "[format('{0}-workload', parameters('labName'))]"
$definitionNameExpression = $definition.name.TrimStart('[').TrimEnd(']')
$expectedDefinitionId = "[subscriptionResourceId('Microsoft.Authorization/policyDefinitions', $definitionNameExpression)]"
if ($assignmentDeployment.resourceGroup -ne $expectedScope -or
    $assignmentDeployment.properties.parameters.policyDefinitionId.value -ne $expectedDefinitionId -or
    $assignment.properties.policyDefinitionId -ne "[parameters('policyDefinitionId')]" -or
    $assignment.name -ne 'deny-public-blob' -or
    $assignment.properties.enforcementMode -ne 'Default') {
    throw 'Expected an enforced policy assignment in the workload resource group.'
}
if ($workload.parameters.allowBlobPublicAccess.defaultValue -isnot [bool] -or
    $workload.parameters.allowBlobPublicAccess.defaultValue -or
    $storage.properties.allowBlobPublicAccess -ne "[parameters('allowBlobPublicAccess')]" -or
    $storage.properties.publicNetworkAccess -ne 'Disabled') {
    throw 'Expected the storage account to disable anonymous blob access by default and disable public network access.'
}

Write-Output 'Compiled both Bicep entry points and verified policy scope, deny rule, and workload defaults.'
