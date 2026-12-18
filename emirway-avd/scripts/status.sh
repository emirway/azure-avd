#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
rg="$(terraform output -raw resource_group)"
sub="$(az account show --query id -o tsv)"
az vm list -g "$rg" --show-details --query '[].{name:name,power:powerState,privateIP:privateIps}' -o table
pools="$(terraform output -json host_pools | python3 -c 'import json,sys;print("\n".join(json.load(sys.stdin).values()))')"
while IFS= read -r pool; do
  [[ -n "$pool" ]] || continue
  echo "Host pool: $pool"
  az rest --method get --url "https://management.azure.com/subscriptions/$sub/resourceGroups/$rg/providers/Microsoft.DesktopVirtualization/hostPools/$pool/sessionHosts?api-version=2024-04-03" --query 'value[].{host:name,status:properties.status,sessions:properties.sessions,allowNew:properties.allowNewSession}' -o table
done <<< "$pools"
