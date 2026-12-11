# Runs SmartAssembly.com, echoing its output. Returns the output text and exit code.
function Invoke-SmartAssembly {
    param([Parameter(Mandatory, ValueFromRemainingArguments)] [string[]] $Arguments)

    $lines = & SmartAssembly.com @Arguments 2>&1 | ForEach-Object { "$_" }
    $exitCode = $LASTEXITCODE
    $lines | Write-Host
    [pscustomobject]@{ Output = ($lines -join "`n"); ExitCode = $exitCode }
}

# The edition SmartAssembly reports in its banner, e.g. Professional or Evaluation; $null if there is no banner.
function Get-SmartAssemblyEdition([string] $Output) {
    if ($Output -match 'SmartAssembly v[\d.]+ (\w+)') { $Matches[1] }
}

# Runs SmartAssembly.com until $Succeeded accepts the result, waiting longer between attempts, since the Red Gate
# activation server times out intermittently. Returns the last result.
function Invoke-SmartAssemblyWithRetry {
    param(
        [Parameter(Mandatory)] [string[]] $Arguments,
        [Parameter(Mandatory)] [scriptblock] $Succeeded,
        [int[]] $DelaysSeconds = @(15, 30, 60)
    )

    $result = Invoke-SmartAssembly @Arguments
    foreach ($delay in $DelaysSeconds) {
        if (& $Succeeded $result) { break }
        Write-Host "Retrying in $delay seconds..."
        Start-Sleep -Seconds $delay
        $result = Invoke-SmartAssembly @Arguments
    }
    $result
}
