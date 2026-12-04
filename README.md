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

### Compare with the enterprise layout

```mermaid
flowchart TB
    T[Microsoft Entra tenant] --> R[Tenant root management group]
    R --> I[Intermediate root management group]
    I --> PM[Platform management group]
    I --> LM[Landing zones management group]
    I --> SM[Sandbox management group]
    PM --> ID[Identity subscription]
    PM --> MG[Management subscription]
    PM --> CN[Connectivity subscription]
    LM --> CO[Corp management group]
    LM --> ON[Online management group]
    CO --> CA[Application landing zone subscriptions]
    ON --> OA[Application landing zone subscriptions]
    SM --> SS[Sandbox subscriptions]
```

| Enterprise layout | In this lab |
| --- | --- |
| Management group hierarchy with inherited policy | Not modeled. The policy definition is at subscription scope, and the assignment is at resource-group scope. |
| Platform subscriptions (identity, management, connectivity) | The `alz-lab-platform` resource group with one virtual network. |
| Application landing zone subscription | The `alz-lab-workload` resource group with one storage account. |
| Policy assigned at a management group | The `deny-public-blob` assignment on the workload resource group. |
| Sandbox subscription | The single sandbox subscription that holds the whole lab. |

### Design areas

Microsoft groups landing zone decisions into eight design areas. This table shows which ones the lab covers. [Microsoft Azure landing zone design areas](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/design-areas)

| Design area | In this lab | Where to look, or why it's out of scope |
| --- | --- | --- |
| Azure billing and Microsoft Entra tenant | Not in lab | Uses an existing tenant and one sandbox subscription. Enrollment and billing setup need organization-level access. |
| Identity and access management | Partially | The [Access model](#access-model) section documents the roles. The lab doesn't create role assignments. `workload.bicep` disables shared key access, so data access requires Microsoft Entra ID. |
| Resource organization | Partially | `main.bicep` creates separate platform and workload resource groups. Management groups and dedicated subscriptions aren't modeled. |
| Network topology and connectivity | Partially | `platform.bicep` creates one virtual network and subnet. No hub, peering, DNS, or private endpoint. |
| Security | Partially | `workload.bicep` disables anonymous blob access, public network access, and shared key access, and requires TLS 1.2. |
| Management | Not in lab | Monitoring, logging, and backup would add cost and need a live subscription. |
| Governance | Partially | `main.bicep` defines one deny policy, and `governance.bicep` assigns it to the workload group. Management group policy inheritance, initiatives, cost management, and compliance reporting aren't modeled. |
| Platform automation and DevOps | Partially | Everything is Bicep, and `verify.ps1` runs offline checks. There is no CI/CD pipeline. |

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

## Access model

These are the Azure built-in roles each task needs. Grant the smallest set that works. [Microsoft Azure built-in roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles)

| Task | Role | Scope |
| --- | --- | --- |
| Deploy `main.bicep` (resource groups, policy definition, policy assignment) | Owner, or Contributor plus Resource Policy Contributor | Sandbox subscription |
| Deploy `workload.bicep` | Contributor or Storage Account Contributor | `alz-lab-workload` resource group |
| Read resources and settings | Reader | Subscription or resource group |
| Read blob data | Storage Blob Data Reader | Storage account |

- Contributor alone can't deploy `main.bicep`. It excludes writing policy definitions and assignments. Resource Policy Contributor adds those rights.
- Workload deployers shouldn't hold policy write rights. Without them, they can't change or remove the `deny-public-blob` guardrail that governs their deployments.
- `workload.bicep` sets `allowSharedKeyAccess` to `false`, so account keys don't work. Data access requires Microsoft Entra ID roles, such as Storage Blob Data Reader. Public network access is also disabled, so data requests need a private network path, which this lab doesn't build.

## Optional live exercise

> [!WARNING]
> This exercise wasn't run for this version of the lab. It creates billable resources and needs a sandbox subscription. Review the cost before you start. The commands use the Azure CLI and the default `labName` of `alz-lab`. Replace `<region>` with your region, such as `eastus`.

1. Confirm the sandbox subscription and region, permission to deploy the templates and write policy definitions and assignments, any inherited policies, and the expected cost of the resources. Understand who has deployment access through Azure RBAC and what Azure Policy allows those users to deploy. See [Access model](#access-model).

   ```powershell
   az account show
   ```

2. Review a subscription-scope `what-if` for `main.bicep`. After approving the changes, deploy the foundation. Verify the assignment is at the workload resource-group scope, and allow time for policy changes to propagate before testing.

   ```powershell
   az deployment sub what-if --location <region> --template-file main.bicep --parameters location=<region>
   az deployment sub create --location <region> --template-file main.bicep --parameters location=<region>
   az policy assignment show --name deny-public-blob --resource-group alz-lab-workload
   ```

3. Review a resource-group-scope `what-if` for `workload.bicep` in the workload group, then deploy with the default `allowBlobPublicAccess` value. Read back the storage settings to check they match the template.

   ```powershell
   az deployment group what-if --resource-group alz-lab-workload --template-file workload.bicep
   az deployment group create --resource-group alz-lab-workload --template-file workload.bicep
   az storage account list --resource-group alz-lab-workload --query "[].{name:name,blob:allowBlobPublicAccess,network:publicNetworkAccess}"
   ```

   Expect `blob` to be `false` and `network` to be `Disabled`.

4. Submit the same workload template with `allowBlobPublicAccess=true` against the workload group, using an empty lab account and leaving public network access disabled. A passing test returns `RequestDisallowedByPolicy` and identifies the lab's `deny-public-blob` assignment. A denial from an inherited policy, name collision, or permission error leaves the lab guardrail unverified. If the update succeeds, restore `allowBlobPublicAccess=false` and check the policy scope and propagation. [Microsoft Azure Policy denial troubleshooting](https://learn.microsoft.com/en-us/azure/azure-resource-manager/troubleshooting/error-policy-requestdisallowedbypolicy)

   ```powershell
   az deployment group create --resource-group alz-lab-workload --template-file workload.bicep --parameters allowBlobPublicAccess=true
   ```

5. After reviewing the inventory, remove the lab workload and platform resource groups, which removes the resource-group-scoped assignment. Then remove the lab's subscription-scoped custom policy definition once no assignments reference it. Confirm the two resource groups and the policy definition are gone.

   ```powershell
   az resource list --resource-group alz-lab-workload --output table
   az resource list --resource-group alz-lab-platform --output table
   az group delete --name alz-lab-workload --yes
   az group delete --name alz-lab-platform --yes
   az policy definition delete --name alz-lab-deny-public-blob
   az group exists --name alz-lab-workload
   az group exists --name alz-lab-platform
   az policy definition show --name alz-lab-deny-public-blob
   ```

   Both `az group exists` commands should return `false`. The last command should fail with a not-found error.

### Observed results

Fill in this table after a live run.

| Check | Result |
| --- | --- |
| `main.bicep` what-if summary | Not yet run |
| `workload.bicep` deployment and storage settings | Not yet run |
| Denial error code and assignment name | Not yet run |
| Cleanup confirmed | Not yet run |

To extend the exercise, compare the lab with Microsoft's platform landing zone accelerator and identify where identity, shared connectivity, operations, governance, and deployment automation fit at larger scale. [Microsoft Cloud Adoption Framework design areas](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/ready/landing-zone/design-areas)
