[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot 'Common.ps1')

Write-Verbose "Deactivate SmartAssembly..."

Get-Command "SmartAssembly.com" -ErrorAction Stop | Out-Null

$notActivated = 'is not activated'
$result = Invoke-SmartAssemblyWithRetry -Arguments '/deactivateSerial' `
    -Succeeded { $args[0].ExitCode -eq 0 -or $args[0].Output -match $notActivated }

if ($result.Output -match $notActivated) {
    Write-Host "::warning::SmartAssembly was not activated, so there was nothing to deactivate."
}
elseif ($result.ExitCode -ne 0) {
    # Left activated, the serial number is held by a runner that no longer exists, and later runs cannot activate it.
    Write-Host ("::error::Unable to deactivate SmartAssembly. Its serial number is still activated on this runner; " +
        "deactivate it from the Red Gate licensing portal before the next run.")
    exit 1
}
