#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
if [[ -f backend.hcl ]]; then
  echo "backend.hcl exists; refusing to overwrite. Preserve existing state and use the bootstrap root directly for changes."
  exit 1
fi
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
export ARM_TENANT_ID="$(az account show --query tenantId -o tsv)"
./scripts/discover-subscription.sh
terraform -chdir=bootstrap init -input=false
trap 'rm -f bootstrap/bootstrap.tfplan' EXIT
terraform -chdir=bootstrap validate
terraform -chdir=bootstrap plan -input=false -out=bootstrap.tfplan "$@"
read -rp 'Review the subscription and plan. Type BOOTSTRAP to create state storage: ' confirm
if [[ "$confirm" != BOOTSTRAP ]]; then echo 'Cancelled.'; exit 0; fi
terraform -chdir=bootstrap apply -input=false bootstrap.tfplan
terraform -chdir=bootstrap output -raw backend_config > backend.hcl
echo
echo "backend.hcl generated. Allow RBAC propagation, then run scripts/deploy.sh."
echo "Protect and back up bootstrap/terraform.tfstate separately."
