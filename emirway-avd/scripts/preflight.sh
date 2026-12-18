#!/usr/bin/env bash
set -euo pipefail
# Usage: ./scripts/preflight.sh SUBSCRIPTION_ID [LOCATION] [VM_SIZE]
sub="${1:?Subscription ID required}"
loc="${2:-centralus}"
size="${3:-Standard_D8as_v5}"
command -v az >/dev/null
command -v terraform >/dev/null
az account set --subscription "$sub"
az account show --query '{subscription:id,tenant:tenantId,account:user.name}' -o table
for rp in Microsoft.DesktopVirtualization Microsoft.Compute Microsoft.Network Microsoft.Storage Microsoft.Insights Microsoft.OperationalInsights; do
  az provider register --namespace "$rp" --wait -o none
done
az vm image show --location "$loc" --urn microsoftwindowsdesktop:windows-11:win11-25h2-avd:latest --query '{id:id,version:name}' -o table
az vm list-skus --location "$loc" --resource-type virtualMachines --size "$size" --all --query "[?name=='$size'].{name:name,restrictions:restrictions}" -o json
az vm list-usage --location "$loc" -o table
echo "Review quota and SKU restrictions above; this does not reserve capacity."
