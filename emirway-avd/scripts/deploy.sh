#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
[[ -f backend.hcl && -f terraform.tfvars ]] || { echo "Create backend.hcl and terraform.tfvars first."; exit 1; }
# Bind the deployment to the subscription recorded in Terraform-generated backend.hcl.
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
export ARM_TENANT_ID="$(az account show --query tenantId -o tsv)"
backend_sub="$(sed -nE 's/^[[:space:]]*subscription_id[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' backend.hcl)"
backend_tenant="$(sed -nE 's/^[[:space:]]*tenant_id[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' backend.hcl)"
[[ "$backend_sub" == "$ARM_SUBSCRIPTION_ID" && "$backend_tenant" == "$ARM_TENANT_ID" ]] || { echo "Selected Azure CLI subscription/tenant does not match backend.hcl. Select the correct account."; exit 1; }

if [[ -z "${TF_VAR_admin_password:-}" ]]; then
  read -rsp 'Windows local admin password: ' TF_VAR_admin_password; echo
  export TF_VAR_admin_password
fi
trap 'rm -f deployment.tfplan; unset TF_VAR_admin_password' EXIT
terraform init -input=false -backend-config=backend.hcl
terraform validate
terraform plan -input=false -out=deployment.tfplan -var="subscription_id=$ARM_SUBSCRIPTION_ID" -var="tenant_id=$ARM_TENANT_ID"
read -rp 'Review the plan. Type APPLY to continue: ' confirm
if [[ "$confirm" != APPLY ]]; then echo 'Cancelled.'; exit 0; fi
terraform apply -input=false deployment.tfplan
terraform output
