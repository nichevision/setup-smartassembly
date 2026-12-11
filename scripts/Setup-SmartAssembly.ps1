[CmdletBinding()]
param(
    [Parameter(Mandatory=$True)]
    [string] $SerialNumber,

    [Parameter(Mandatory=$True)]
    [string] $ConnectionString,

    [Parameter(Mandatory=$True)]
    [string] $DbServer,

    [Parameter()]
    [string] $Version
)

. (Join-Path $PSScriptRoot 'Common.ps1')

Write-Verbose "Installing SmartAssembly..."

$NugetArgs = [System.Collections.ArrayList] @(
    "install";
    "RedGate.SmartAssembly.Installer";
    "-OutputDirectory";
    ".\";
)

if ($Version) {
    $NugetArgs.Add("-Version") | Out-Null
    $NugetArgs.Add("$Version") | Out-Null
}

nuget.exe @NugetArgs

if (!$?) {
    throw "Failed to install RedGate SmartAssembly with arguments: $NugetArgs"
}

if ($Version) {
    $saExtractPath = ".\RedGate.SmartAssembly.Installer.$Version\tools"    
}
else {
    $saExtractPath = ".\RedGate.SmartAssembly.Installer*\tools"
}
$saInstallLocation = ".\tools\SA\"
if (!(Test-Path $saInstallLocation)) {
    New-Item -ItemType Directory $saInstallLocation
}
$saInstallLocation = (Get-Item $saInstallLocation).FullName

if ($Version) {
    $msiPath = (Get-ChildItem "$saExtractPath\SmartAssembly_$($Version)_x64.msi").FullName
}
else {
    $msiPath = (Get-ChildItem "$saExtractPath\SmartAssembly_*_x64.msi").FullName
}

Write-Verbose "Installing SmartAssembly from $msiPath into $saInstallLocation"
$p = Start-Process -FilePath msiexec -Args "/i `"$msiPath`" INSTALLDIR=`"$saInstallLocation`" RG_LICENSE=`"$SerialNumber`" RG_WARNING=`"Ignore`" REBOOT=`"ReallySuppress`" RG_I=`"Red Gate Software Ltd.`"" -Wait -Verbose -PassThru

if ($p.ExitCode -ne 0) {
    throw "SmartAssembly installation failed. Installer exited with code: $($p.ExitCode)"
}

$env:PATH += ";$saInstallLocation"

$settingsArgs = @('/settings', '/dbType=SQLServer', "/dbConn=$ConnectionString", "/dbServer=$DbServer")
$settings = Invoke-SmartAssembly @settingsArgs

# The installer falls back to the Evaluation edition, without an error, when it cannot activate the serial number.
if ((Get-SmartAssemblyEdition $settings.Output) -eq 'Evaluation') {
    Write-Host "SmartAssembly was not activated by the installer. Activating the serial number..."
    Invoke-SmartAssemblyWithRetry -Arguments "/activateSerial=$SerialNumber" -Succeeded { $args[0].ExitCode -eq 0 } |
        Out-Null
    $settings = Invoke-SmartAssembly @settingsArgs
}

$edition = Get-SmartAssemblyEdition $settings.Output
if (-not $edition -or $edition -eq 'Evaluation') {
    throw ("SmartAssembly is running as the $(if ($edition) { $edition } else { 'unknown' }) edition. The serial number " +
        "could not be activated, possibly because all of its activations are in use, e.g. by an earlier run that " +
        "failed to deactivate it. Deactivate it from the Red Gate licensing portal, then rerun.")
}

# Github Actions syntax for modifying the system path
# https://docs.github.com/en/actions/reference/workflow-commands-for-github-actions#adding-a-system-path
echo "$saInstallLocation" | Out-File -FilePath $env:GITHUB_PATH -Encoding utf8 -Append
