# Azure Landing Zone Lab

Learn how to organize an Azure environment, separate platform and workload responsibilities, and govern a workload with Azure Policy. You can compile and inspect this lab locally without an Azure account. A future live exercise requires a sandbox subscription and a separate cost review.

## Architecture

```mermaid
flowchart TB
    S[Sandbox subscription]
    S --> P[Platform resource group]
    S --> W[Workload resource group]
    S --> D[Custom Azure Policy definition]
    P --> V[Virtual network and subnet]
    W --> A[Azure Policy assignment]
    D --> A
    W --> B[Storage account]
    A -->|Checks storage account configuration| B
```

Both resource groups are in one sandbox subscription. The policy definition lives at subscription scope so it can be reused. The assignment lives at workload resource-group scope and governs the storage workload. The virtual network is a platform example. The storage account has public network access disabled and has no private endpoint in this lab.

In the enterprise architecture, platform services and workloads can have dedicated subscriptions. Management groups organize those subscriptions and allow policies to be inherited. A resource group lets this lab demonstrate policy scope but does not have the same access, billing, quota, or governance boundaries as a dedicated subscription. [Microsoft Cloud Adoption Framework landing zone overview](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/)

## Walk through the files

| File | What to look for |
| --- | --- |
| [`main.bicep`](main.bicep) | The subscription entry point. It creates the two resource groups and defines the policy, which denies storage accounts configured to allow anonymous blob access. |
| [`platform.bicep`](platform.bicep) | The virtual network and subnet in the platform resource group. |
| [`governance.bicep`](governance.bicep) | The assignment that applies the subscription policy definition to the workload resource group. Compare this scope with the policy definition's scope. |
| [`workload.bicep`](workload.bicep) | A separate workload deployment. Anonymous blob access is disabled by default. Public network access is disabled independently. |
| [`verify.ps1`](verify.ps1) | The offline build and template checks. Run this after changing a template. |

## Run the free local exercise

1. Install the standalone Bicep CLI and open PowerShell in this directory. [Microsoft Bicep installation guide](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/install)
2. Run the checks. Pass `-BicepPath` with the full path to `bicep.exe` if it is not on your `PATH`.

   ```powershell
   .\verify.ps1
   ```

3. Open `main.bicep` and follow the policy definition ID into the assignment in `governance.bicep`. Then open `workload.bicep` and find the settings for anonymous blob access and public network access. Think through which setting the policy evaluates and which scope it evaluates it in.

The local checks examine the infrastructure definitions. Azure Resource Manager validation, policy enforcement, and Azure RBAC require a live sandbox.

### Try breaking the guardrail locally

Copy the four Bicep files and `verify.ps1` into a scratch folder. Run the verifier there to establish a passing baseline. Apply one change at a time, predict the result, then run the verifier again. Restore the changed file before trying the next row.

| Change in your copy | Expected verifier result | What the change would do in Azure |
| --- | --- | --- |
| In `main.bicep`, change the **governance** module's scope from `workloadGroup` to `platformGroup`. | Rejects the assignment scope. | The assignment would govern the platform group and leave the workload group outside its scope. |
| In `main.bicep`, change the policy effect from `'deny'` to `'audit'`. | Rejects the policy effect. | This policy would report matching resources and allow their creation. |
| In `workload.bicep`, set the `allowBlobPublicAccess` parameter default to `true`. | Rejects the storage default. | With the original deny policy in effect, the workload's default configuration would be blocked in its assigned scope. |

These changes still compile. The errors come from the local verifier's checks on the compiled templates.

## Optional live exercise

1. Confirm the sandbox subscription and region, permission to deploy the templates and write policy definitions and assignments, any inherited policies, and the expected cost of the resources. Understand who has deployment access through Azure RBAC and what Azure Policy allows those users to deploy.
2. Review a subscription-scope `what-if` for `main.bicep`. After approving the changes, deploy the foundation. Verify the assignment is at the workload resource-group scope, and allow time for policy changes to propagate before testing.
3. Review a resource-group-scope `what-if` for `workload.bicep` in the workload group, then deploy with the default `allowBlobPublicAccess` value. Read back the storage settings to check they match the template.
4. Submit the same workload template with `allowBlobPublicAccess=true` against the workload group, using an empty lab account and leaving public network access disabled. A passing test returns `RequestDisallowedByPolicy` and identifies the lab's `deny-public-blob` assignment. A denial from an inherited policy, name collision, or permission error leaves the lab guardrail unverified. If the update succeeds, restore `allowBlobPublicAccess=false` and check the policy scope and propagation. [Microsoft Azure Policy denial troubleshooting](https://learn.microsoft.com/en-us/azure/azure-resource-manager/troubleshooting/error-policy-requestdisallowedbypolicy)
5. After reviewing the inventory, remove the lab workload and platform resource groups, which removes the resource-group-scoped assignment. Then remove the lab's subscription-scoped custom policy definition once no assignments reference it. Confirm the two resource groups and the policy definition are gone.

To extend the exercise, compare the lab with Microsoft's platform landing zone accelerator and identify where identity, shared connectivity, operations, governance, and deployment automation fit at larger scale. [Microsoft Cloud Adoption Framework design areas](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/design-areas)
