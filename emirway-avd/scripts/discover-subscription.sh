#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
# Azure CLI establishes authentication and selects provider context; Terraform reads Azure.
# Explicit environment variables avoid AzureRM v4 provider initialization ambiguity.
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"
export ARM_TENANT_ID="$(az account show --query tenantId -o tsv)"
terraform -chdir=discovery init -input=false
terraform -chdir=discovery apply -auto-approve -input=false
terraform -chdir=discovery output -json subscription
