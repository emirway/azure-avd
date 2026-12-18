# Run as an authorized Entra administrator against the intended tenant.
param([Parameter(Mandatory=$true)][string]$TenantId)
$ErrorActionPreference='Stop'
Import-Module Microsoft.Graph.Authentication
Import-Module Microsoft.Graph.Applications
Connect-MgGraph -TenantId $TenantId -Scopes 'Application.Read.All','Application-RemoteDesktopConfig.ReadWrite.All' -NoWelcome
$sp = Get-MgServicePrincipal -Filter "AppId eq '270efc09-cd0d-444b-a71f-39af4910ec45'"
if (-not $sp) { throw 'Windows Cloud Login missing; follow Microsoft SSO prerequisites to provision it.' }
Update-MgServicePrincipalRemoteDesktopSecurityConfiguration -ServicePrincipalId $sp.Id -IsRemoteDesktopProtocolEnabled
Get-MgServicePrincipalRemoteDesktopSecurityConfiguration -ServicePrincipalId $sp.Id
Disconnect-MgGraph
