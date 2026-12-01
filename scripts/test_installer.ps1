[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Installer,
    [Parameter(Mandatory=$true)][string]$EvidenceDirectory,
    [string]$ExpectedCommit,
    [switch]$TestConsentFailure
)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'System-changing installer tests run only on disposable Actions runners' }
$Installer = (Resolve-Path $Installer).Path
New-Item -ItemType Directory -Force $EvidenceDirectory | Out-Null
$evidence = (Resolve-Path $EvidenceDirectory).Path
$installDir = Join-Path $env:ProgramFiles 'BeeOne NCM Installer E2E'
if (Test-Path $installDir) { throw 'Expected a clean installation directory' }
$base = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', "/DIR=`"$installDir`"")
$state = $null
$success = $false
function Run-Setup([string]$Path, [string[]]$Arguments) {
    Write-Host "Executing: $Path $($Arguments -join ' ')"
    $process = Start-Process $Path -ArgumentList $Arguments -PassThru
    if (-not $process.WaitForExit(180000)) { Stop-Process -Id $process.Id -Force; throw 'Installer process timed out' }
    $process.Refresh()
    return $process.ExitCode
}
try {
    if ($TestConsentFailure) {
        $code = Run-Setup -Path $Installer -Arguments ($base + "/LOG=`"$evidence/no-consent.log`"")
        if ($code -eq 0 -or (Test-Path "$installDir/driver-install-state.json")) { throw 'Installer proceeded without explicit test certificate consent' }
        Write-Host "No-consent path correctly rejected with exit code $code"
    }
    foreach ($attempt in @(1, 2)) {
        $code = Run-Setup -Path $Installer -Arguments ($base + @('/TASKS=trusttestcert', "/LOG=`"$evidence/install-$attempt.log`""))
        if ($code -notin @(0, 3010)) { throw "Installer failed with exit code $code" }
        $state = Get-Content "$installDir/driver-install-state.json" -Raw | ConvertFrom-Json
        if (-not $state.driver_store_verified -or -not $state.driver_owned -or $state.published_inf -notmatch '^oem\d+\.inf$') { throw 'Driver Store staging/ownership evidence missing' }
        if ($ExpectedCommit -and $state.commit -ne $ExpectedCommit) { throw 'Installed payload commit mismatch' }
        $driver = Get-WindowsDriver -Online -Driver $state.published_inf
        if ((Get-FileHash $driver.OriginalFileName -Algorithm SHA256).Hash.ToLowerInvariant() -ne $state.inf_sha256) { throw 'Installed Driver Store INF hash mismatch' }
        foreach ($cert in $state.added_certificates) {
            if (-not (Test-Path "Cert:\LocalMachine\$($cert.store)\$($cert.thumbprint)")) { throw 'Selected certificate trust not present' }
        }
        Copy-Item "$installDir/driver-install-state.json" "$evidence/install-state-$attempt.json"
        Write-Host "Attempt $attempt verified: $($state.published_inf), commit $($state.commit)"
    }
    Copy-Item "$installDir/logs" "$evidence/driver-logs" -Recurse
    # A damaged ownership record must block removal, preserve files and fail.
    $originalState = Get-Content "$installDir/driver-install-state.json" -Raw
    $invalidState = $originalState | ConvertFrom-Json
    $invalidState.owned_packages[0].inf_sha256 = ('0' * 64)
    $invalidState | ConvertTo-Json -Depth 6 | Set-Content "$installDir/driver-install-state.json" -Encoding UTF8
    try {
        $code = Run-Setup -Path "$installDir/unins000.exe" -Arguments @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$evidence/uninstall-identity-rejected.log`"")
        if ($code -eq 0 -or -not (Test-Path "$installDir/installer/Manage-Driver.ps1")) { throw 'Uninstaller did not preserve files on an ownership mismatch' }
        $null = Get-WindowsDriver -Online -Driver $state.published_inf
    } finally { $originalState | Set-Content "$installDir/driver-install-state.json" -Encoding UTF8 }
    $code = Run-Setup -Path "$installDir/unins000.exe" -Arguments @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$evidence/uninstall.log`"")
    if ($code -notin @(0, 3010)) { throw "Uninstaller failed: $code" }
    if (@(Get-WindowsDriver -Online -All | Where-Object { $_.Driver -eq $state.published_inf }).Count -ne 0) { throw 'Owned driver remained in Driver Store' }
    foreach ($cert in $state.added_certificates) {
        if (Test-Path "Cert:\LocalMachine\$($cert.store)\$($cert.thumbprint)") { throw 'Owned test certificate remained after uninstall' }
    }
    if (Test-Path "$installDir/installer/Manage-Driver.ps1") { throw 'Installed payload remained after uninstall' }
    $success = $true
    [ordered]@{ installer = (Split-Path $Installer -Leaf); sha256 = (Get-FileHash $Installer -Algorithm SHA256).Hash.ToLowerInvariant(); commit = $state.commit; published_inf = $state.published_inf; installed_twice = $true; uninstall_verified = $true; certificate_cleanup_verified = $true; hardware_binding_verified = $false } |
        ConvertTo-Json | Set-Content "$evidence/result.json" -Encoding UTF8
    Write-Host 'Actual EXE install, reinstall, Driver Store, uninstall and certificate cleanup verified'
} finally {
    if (-not $success -and (Test-Path "$installDir/logs")) { Copy-Item "$installDir/logs" "$evidence/failure-driver-logs" -Recurse -Force }
}
