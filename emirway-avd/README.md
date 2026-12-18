# EMIRWAY | Azure Virtual Desktop (AVD)

Fresh Terraform project. Windows 11 Enterprise multi-session, Microsoft Entra joined, pooled desktops, no AD domain controller and no publicly exposed RDP port. The starter deploys one dispatch VM; optional separate pools, FSLogix and autoscale are included. No Azure credentials are embedded and no deployment is performed by copying these files.

## Architecture
Windows App/browser -> Microsoft Entra ID MFA/SSO -> AVD workspace/application group -> AVD broker/reverse connect -> private Windows session hosts. A Standard NAT Gateway provides a fixed outbound IPv4. Optional Azure Files SMB shares use private endpoint/DNS and Entra Kerberos. Log Analytics receives workspace, application group and host pool platform diagnostics (guest performance collection is not configured).

## 1. Prerequisites

* Azure commercial cloud subscription in the same Entra tenant as employees; verify eligible **AVD user licensing** before use (e.g. applicable Microsoft 365 Business Premium/Enterprise or Windows Enterprise/VDA license). Office activation is separate.
* Install Terraform 1.11.4, Azure CLI, Bash, Python 3. PowerShell 7 + Microsoft Graph PowerShell modules for SSO setup. On Windows use WSL or Git Bash for shell scripts.
* For initial provisioning, an authorized administrator with Azure resource creation and role-assignment permissions (e.g. subscription Owner, or Contributor plus appropriate RBAC administration privileges). Tenant admin is separate for SSO/Conditional Access. Use limited privileges for routine operations.
* In Entra admin center create security groups AVD-Dispatch, AVD-Accounting, AVD-Safety, AVD-Fleet, AVD-Admins. Copy their **Object IDs**. Start with empty groups or IT pilot users only. Do not add all staff yet.
* Verify vCPU quota, VM SKU regional availability and Windows 11 25H2 AVD marketplace image. Select a supported region near users; Central US is an initial choice, not mandatory.
* Configure user MFA with Conditional Access for Azure Virtual Desktop and Windows Cloud Login; test with pilot and emergency-access exclusions. Do not disable MFA broadly. See references.

## 2. Authenticate and discover your existing subscription with Terraform

Do not create or delete an Azure subscription. Terraform uses a data source to read the one you already created.

```bash
az login
az account list -o table
# Only if you have more than one subscription:
az account set --subscription "Your subscription name or ID"

./scripts/discover-subscription.sh
```

This initializes the independent discovery Terraform root and applies data sources only. The script exports the current CLI context to ARM_SUBSCRIPTION_ID / ARM_TENANT_ID automatically so AzureRM v4 has a definite subscription. Terraform reads the existing subscription with azurerm_subscription and the authenticated principal with azurerm_client_config. It prints the name, ID, tenant, state and authenticated object ID. No resources are created or deleted; provider auto-registration is disabled for the discovery root.

For a manual Terraform-only invocation after authentication, use:
```bash
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
export ARM_TENANT_ID="$(az account show --query tenantId -o tsv)"
terraform -chdir=discovery init
terraform -chdir=discovery apply
terraform -chdir=discovery output -json subscription
```
The discovery state is local and should not be committed. Discovery is separate from the AVD remote backend to avoid circular bootstrapping.

Optional preflight checks:
```bash
./scripts/preflight.sh "$ARM_SUBSCRIPTION_ID" centralus Standard_D8as_v5
```
If you ran the discovery script rather than exporting variables in your own shell, use `$(az account show --query id -o tsv)` as the first preflight argument. Preflight registers providers and shows capacity information; it does not create VMs. Resolve region, quota and SKU restrictions before deployment.

## 3. Provision Terraform remote state using Terraform

```bash
./scripts/bootstrap-state.sh
```

The independent bootstrap Terraform root reads your existing subscription, creates a protected state resource group, storage account and private container, assigns Storage Blob Data Contributor to the current principal and generates backend.hcl from its outputs. You must approve the plan before billable resources are created. State-account name defaults to a deterministic globally unique candidate based on the subscription ID; override if necessary:

```bash
./scripts/bootstrap-state.sh -var="location=centralus" -var="storage_account_name=emrtfstate12345"
```

Allow RBAC propagation before initializing the main deployment. The bootstrap configuration intentionally begins with local state: the backend cannot create itself. Protect its state and backup securely; never commit or delete it. Do not reuse the same bootstrap local state for a different subscription. If backend.hcl already exists, the script will not overwrite it. Use existing state infrastructure instead of rerunning bootstrap against manually created resources. An alternative existing-account backend.hcl must include its subscription_id and tenant_id. Restrict state storage network access to trusted deployment runners where practical; shared-key authentication and blob public access are disabled.

## 4. Configure environment

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit only pool group_object_id and optional settings such as region, size, host count and admin_group_object_id. Subscription/tenant IDs are no longer required in tfvars; the deployment script obtains them from your CLI context, confirms they match backend.hcl and explicitly passes them to Terraform. Keep the default one pooled dispatch host for initial testing. Set a unique strong local VM admin password when deploy.sh prompts; don't use your Azure account password. Alternatively export TF_VAR_admin_password interactively.

Use a distinct prefix and state key for each environment. If using raw Terraform commands instead of scripts, explicitly export ARM_SUBSCRIPTION_ID and ARM_TENANT_ID and confirm backend and provider are in the intended subscription first.

## 5. Deploy and test
```bash
./scripts/deploy.sh
```
The script initializes the Azure backend, validates, builds a saved plan and asks you to type APPLY. Plan files are sensitive and removed when the script finishes. It will create billable Azure resources after approval.

Set up Entra SSO using an authorized tenant administrator. If Windows Cloud Login does not exist, follow the official SSO prerequisite procedure.
```powershell
Install-Module Microsoft.Graph.Authentication -Scope CurrentUser
Install-Module Microsoft.Graph.Applications -Scope CurrentUser
./scripts/enable-sso.ps1 -TenantId YOUR_TENANT_ID
```
Or use Entra admin center > Devices > Remote connection configuration > Windows Cloud Login > enable Entra authentication. Keep the recommended two-app CA/MFA design. For non-SSO legacy mode only, set sso_enabled=false and follow Entra joined AVD authentication requirements.

Check status (ensure Azure CLI targets the same subscription):
```bash
./scripts/status.sh
terraform output
```
In Azure Portal > Azure Virtual Desktop > Host pools > Session hosts, wait for Available; then restart the VM once, wait for Available again. Sign in as a pilot employee using Windows App or https://windows.cloud.microsoft/ . The application group must show in the feed. Test another unassigned employee cannot connect. RBAC propagation can take several minutes.

Check NAT IP from terraform output outbound_public_ip. No network interface has a public IP and inbound RDP is denied. NAT provides egress only; secure public service connections still use AVD. No direct mstsc connection to an internet-facing VM is intended.

## 6. Persistent profiles (required before scaling any pool above 1 VM)

The pilot intentionally uses local profiles; they do not roam and can be lost if a VM is replaced. Shared profile storage is optional, but multiple hosts per pool are blocked until FSLogix is enabled. Use the following TWO-STAGE rollout before onboarding staff:

1. Edit terraform.tfvars: create_profile_storage=true; set profile_storage_name to a globally unique lowercase Azure storage name; keep enable_fslogix=false; ensure each pool has <=1 host and production membership stays empty. Set admin_group_object_id for share administration.
2. Run deploy.sh. Premium Azure Files, per-department SMB shares, private endpoint/DNS and share-level RBAC are provisioned. Each share reserves the configured quota (default 1 TiB); adjust it for cost.
3. As an authorized tenant admin complete Microsoft Entra Kerberos setup for Azure Files: grant admin consent to the storage application; configure the required cloud-only group SID app manifest tag and the specifically scoped storage CA treatment per Microsoft documentation. Do not weaken AVD MFA. Confirm encryption supports AES and user/group compatibility.
4. Explicitly configure directory/file ACLs on EACH share using the portal's Manage access experience for cloud-only security principals or Microsoft's documented SMB ACL method for hybrid users. Users must be able to create/access their own container, not read others. Admins need appropriate elevated rights. A share-level role is not a substitute for NTFS ACLs. Use the official recommended profile permissions, not blanket Everyone full control.
5. Verify the current supported FSLogix release is already present on each Marketplace VM (Get-Service frxsvc). If missing or outdated, install/update Microsoft FSLogix via Intune or an approved VM management channel before enabling. Keep staff off the hosts while switching profiles; back up any pilot files and migrate existing data intentionally rather than deleting local profiles.
6. Set enable_fslogix=true and apply. The VM run command configures Kerberos/profile registry values and refuses to continue if FSLogix is missing or private SMB is unreachable. Restart hosts. Test with two users, validate container attach, logoff/reconnect, verify one cannot read the other's container, and validate attachment after reconnect to a different VM.
7. Then increase pool host_count; rerun deploy and verify availability. New profile shares require the same permission checks. Storage resources include prevent_destroy; do not disable this casually.

FSLogix disable flag stops managing the run command; it does NOT reverse registry settings already written. To roll back, drain users, take backups and explicitly disable the FSLogix registry setting on hosts, then reboot. Test before reopening.

## 7. Expand department pools
Copy the pools block from examples/departments.tfvars.example into terraform.tfvars. Replace group IDs. Add pools before configuring their corresponding share ACL. Increase host_count only after FSLogix is verified. Pilot size D8as_v5 (8 vCPU, 32 GiB), max_sessions=8 is an initial estimate, not measured capacity. Measure CPU, memory, application load and login times. Keep an N+1 spare after pilot if downtime matters. 24/7 dispatch must retain working capacity.

## 8. Optional autoscale
Get the tenant service principal OBJECT ID (not the app ID):
```bash
az ad sp show --id 9cdead84-a844-4324-93f2-b2e6bb768d07 --query id -o tsv
```
Set avd_service_principal_object_id and enable_autoscale=true, then deploy. If the same role already exists, import the existing role assignment to Terraform rather than creating a duplicate. Azure requires a subscription-scope role; permissions may take time to propagate. If scaling plan creation fails after role assignment, wait for propagation and rerun. Scaling powers existing hosts on/off; it does not create or delete VMs. Default schedule every day 05:00 ramp-up, 07:00 peak, 19:00 ramp-down, 22:00 off-peak Central time. It doesn't force users off and retains minimum capacity. Change schedule in operations.tf to suit dispatch coverage; start VM on connect is intentionally off. Never rely on autoscale for HA without sufficient hosts. Leave autoscale disabled until pilot passes.

## 9. Operations and security
* Rotate local admin credentials using an approved process; do not use them for employee logins. Consider Windows LAPS via Intune. Password changes in Terraform may entail VM replacement; inspect plans.
* Registration key is short lived, rotates during Terraform applies after one day, and lives in protected extension settings and sensitive Terraform state. Registration script verifies signed Microsoft installers and exits if already registered. Rotation refreshes extension settings; it does not intentionally reboot existing registered hosts. On failed registration review extension status, remove stale AVD session record where necessary, then repair/redeploy with a fresh key. Avoid printing tokens.
* For host replacement or reductions: drain host in portal, let users sign out, maintain spare capacity, remove stale session-host record and Entra device record when appropriate. Terraform doesn't own broker session-host registration records. Do not reduce count with active sessions.
* Keep no inbound 3389 or public VM NICs. The public NAT IP is outbound only and is shared across pools. RDP clipboard, drive, USB and printer redirection are restricted by default. These are not full DLP; use endpoint policy, Intune/Defender, updates and least privilege.
* App deployment is separate via Intune or approved image/pipeline; this starter doesn't enroll devices in Intune automatically. Browser, apps, printer policies and any approved corporate site access must be configured per department.
* Log Analytics provides AVD control-plane diagnostics. VM performance/Insights, security alerts, backups, Defender and budget alerts should be configured for production. Azure Files soft delete is not a backup. Plan backup/restore and availability zones where required.
* For security-sensitive state, use encrypted backend with narrowly assigned access, auditing, network restriction and versioning. Avoid Terraform debug logs in production.
* Do not run destroy in production; protected shares require explicit review and backup before deletion. State bootstrap is managed by its own Terraform root, separate from the AVD lifecycle.
* GitHub Actions validates formatting, provider init and configuration without Azure credentials. For deployment use the local scripts. Add GitHub OIDC with environment approval if later automating apply. Never commit .tfvars, backend.hcl, credentials, state or plan files. Commit .terraform.lock.hcl.
* Costs: VMs, disks, NAT/public IP, log ingestion, storage/private endpoint and licensing. Azure bills resources once created; use the Azure pricing calculator for your region. Deallocated VMs still incur disk and other resource costs.

## 10. Acceptance checklist
- Terraform validate and plan succeed on your machine.
- Only expected RG/resources and intended subscription shown in plan.
- Host registered and Available after reboot; Entra joined.
- Pilot user can connect, unassigned user cannot; MFA/SSO verified.
- No public NIC IP and inbound TCP 3389 not exposed.
- Test browser/dispatch apps and permitted output redirection.
- FSLogix (if enabled) verified across two hosts with user isolation.
- Scaling policy (if enabled) tested without interrupting sessions.
- Backups, budget alerts, patching and incident response verified before broad rollout.

## Official references
* AVD prerequisites: https://learn.microsoft.com/azure/virtual-desktop/prerequisites
* Entra joined session hosts: https://learn.microsoft.com/azure/virtual-desktop/azure-ad-joined-session-hosts
* Agent registration: https://learn.microsoft.com/azure/virtual-desktop/add-session-hosts-host-pool
* SSO: https://learn.microsoft.com/azure/virtual-desktop/configure-single-sign-on
* Conditional Access: https://learn.microsoft.com/azure/virtual-desktop/set-up-mfa
* FSLogix with Entra ID: https://learn.microsoft.com/fslogix/how-to-configure-profile-container-entra-id-hybrid
* Azure Files Kerberos: https://learn.microsoft.com/azure/storage/files/storage-files-identity-auth-azure-active-directory-enable
* FSLogix install: https://learn.microsoft.com/fslogix/how-to-install-fslogix
* Autoscale: https://learn.microsoft.com/azure/virtual-desktop/autoscale-create-assign-scaling-plan
* Terraform provider: https://registry.terraform.io/providers/hashicorp/azurerm/4.66.0/docs

## Validation status
Terraform 1.11.4 formatting and pinned provider downloads were verified during preparation. Discovery and bootstrap configuration were added after the initial package; they have not been tested against a live subscription. Full provider schema validation was blocked in the preparation environment by local socket restrictions. No live Azure plan/apply or Windows/Entra/FSLogix test was performed. Run the included validation workflow and pilot acceptance checks before relying on this deployment. Azure permissions/licensing, tenant-specific consent, storage ACLs and MFA are deliberate manual steps.
