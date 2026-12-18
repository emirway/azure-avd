param(
    [Parameter(Mandatory=$true)]
    [string]$RegistrationToken
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

[Net.ServicePointManager]::SecurityProtocol = `
    [Net.SecurityProtocolType]::Tls12

$dir = "C:\AVDInstall"
New-Item -Path $dir -ItemType Directory -Force | Out-Null

$agent = "$dir\AVDAgent.msi"
$boot  = "$dir\AVDBootLoader.msi"

Write-Output "Downloading AVD Agent..."

Invoke-WebRequest `
    -Uri "https://go.microsoft.com/fwlink/?linkid=2310011" `
    -OutFile $agent `
    -UseBasicParsing

Write-Output "Downloading AVD Boot Loader..."

Invoke-WebRequest `
    -Uri "https://go.microsoft.com/fwlink/?linkid=2311028" `
    -OutFile $boot `
    -UseBasicParsing

foreach ($file in @($agent, $boot)) {
    if ((Get-AuthenticodeSignature $file).Status -ne "Valid") {
        throw "Invalid installer signature"
    }
}

Write-Output "Installing AVD Agent..."

$p = Start-Process msiexec.exe `
    -ArgumentList "/i `"$agent`" /quiet /norestart REGISTRATIONTOKEN=$RegistrationToken" `
    -Wait -PassThru

if ($p.ExitCode -notin @(0, 3010)) {
    throw "Agent installation failed: $($p.ExitCode)"
}

Write-Output "Installing AVD Boot Loader..."

$p = Start-Process msiexec.exe `
    -ArgumentList "/i `"$boot`" /quiet /norestart" `
    -Wait -PassThru

if ($p.ExitCode -notin @(0, 3010)) {
    throw "Boot Loader installation failed: $($p.ExitCode)"
}

Start-Service RDAgentBootLoader

Get-Service RDAgentBootLoader

Write-Output "AVD installation completed successfully."