[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$Installer,
    [Parameter(Mandatory=$true)][string]$EvidenceDirectory,
    [string]$ExpectedCommit,
    [ValidateSet('2004', '22h2')][string]$Target = '2004',
    [switch]$TestConsentFailure
)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'System-changing installer tests run only on disposable Actions runners' }
$Installer = (Resolve-Path $Installer).Path
New-Item -ItemType Directory -Force $EvidenceDirectory | Out-Null
$evidence = (Resolve-Path $EvidenceDirectory).Path
$devicePolicy = Get-Content (Join-Path $PSScriptRoot 'beeone-device.json') -Raw | ConvertFrom-Json
$targetProfile = & (Join-Path $PSScriptRoot 'Get-DriverTarget.ps1') -Target $Target
$installDir = Join-Path $env:ProgramFiles "BeeOne NCM Installer E2E $Target"
if (Test-Path $installDir) { throw 'Expected a clean installation directory' }
$base = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', "/DIR=`"$installDir`"")
$state = $null
$success = $false
$script:durations = @()
# One independent legacy scan provides a same-runner baseline. The installer
# itself must not use this servicing-based full-system enumeration anymore.
if ($TestConsentFailure) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $legacyCount = @(Get-WindowsDriver -Online -All).Count
    [ordered]@{ operation = 'legacy-full-driver-scan'; count = $legacyCount; elapsed_ms = $timer.ElapsedMilliseconds } |
        ConvertTo-Json | Set-Content "$evidence/legacy-scan-timing.json" -Encoding UTF8
}
function Run-Setup([string]$Path, [string[]]$Arguments) {
    Write-Host "Executing: $Path $($Arguments -join ' ')"
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process $Path -ArgumentList $Arguments -PassThru
    if (-not $process.WaitForExit(180000)) { Stop-Process -Id $process.Id -Force; throw 'Installer process timed out' }
    $process.Refresh()
    $script:durations += [pscustomobject]@{ executable = (Split-Path $Path -Leaf); arguments = $Arguments; elapsed_ms = $timer.ElapsedMilliseconds; exit_code = $process.ExitCode }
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
        if ($state.target -ne $Target -or $state.minimum_windows_build -ne $targetProfile.minimum_windows_build) { throw 'Installed target profile mismatch' }
        if ($state.beeone_match_policy -ne $devicePolicy.revision) { throw 'Installed BeeOne match policy missing' }
        $installedInf = [System.IO.File]::ReadAllText($state.original_inf)
        if ($installedInf -notmatch ('(?im)^\[Standard\.' + [regex]::Escape($targetProfile.inf_models) + '\]\s*$')) { throw 'Installed INF target decoration mismatch' }
        if ($ExpectedCommit -and $state.commit -ne $ExpectedCommit) { throw 'Installed payload commit mismatch' }
        $driver = Get-WindowsDriver -Online -Driver $state.published_inf
        if ((Get-FileHash $driver.OriginalFileName -Algorithm SHA256).Hash.ToLowerInvariant() -ne $state.inf_sha256) { throw 'Installed Driver Store INF hash mismatch' }
        foreach ($cert in $state.added_certificates) {
            if (-not (Test-Path "Cert:\LocalMachine\$($cert.store)\$($cert.thumbprint)")) { throw 'Selected certificate trust not present' }
        }
        foreach ($hardwareId in $devicePolicy.hardware_ids) {
            if ($installedInf -notmatch ('(?im)^%BeeOne\.DeviceDesc%=UsbNcm_Device,' + [regex]::Escape($hardwareId) + '\s*$')) { throw 'Real Driver Store INF lacks measured BeeOne hardware ID' }
        }
        $uninstallKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\' + $targetProfile.app_id.Substring(1) + '_is1'
        $registration = Get-ItemProperty $uninstallKey
        if ($registration.DisplayName -notlike "*Windows 10 $($targetProfile.version_label)*" -or
            $registration.InstallLocation.TrimEnd('\') -ne $installDir.TrimEnd('\')) {
            throw 'Installer registration belongs to the wrong target or location'
        }
        $setupLog = Get-Content "$evidence/install-$attempt.log" -Raw
        if ($setupLog -notmatch 'language=zhcn') { throw 'Installer did not default to Simplified Chinese' }
        foreach ($stageName in @('Startup', 'ValidatePayload', 'FindExisting', 'TrustCertificate', 'InstallDriver', 'VerifyDriver', 'SaveState', 'Complete')) {
            if ($setupLog -notmatch "BEEONE_STAGE\|$stageName") { throw "Installer did not receive live stage: $stageName" }
        }
        $transcript = Get-Content "$installDir/logs/Install.log" -Raw
        if ($transcript -notmatch 'BEEONE_TOTAL_MS\|\d+' -or $transcript -notmatch 'BEEONE_TIMING\|FindExisting\|\d+') { throw 'Backend timing evidence missing' }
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
    if ($TestConsentFailure) {
        # Independently stage the same package first: the EXE must preserve it.
        $source = Join-Path (Split-Path $PSScriptRoot -Parent) 'dist/stage'
        $externalTrust = @()
        $externalState = $null
        try {
            foreach ($file in Get-ChildItem "$source/ncm-reference/certificates" -Filter '*.cer') {
                $certificate = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($file.FullName)
                foreach ($storeName in @('Root', 'TrustedPublisher')) {
                    $store = [System.Security.Cryptography.X509Certificates.X509Store]::new($storeName, 'LocalMachine')
                    $store.Open('ReadWrite')
                    try {
                        if ($store.Certificates.Find('FindByThumbprint', $certificate.Thumbprint, $false).Count -eq 0) {
                            $store.Add($certificate)
                            $externalTrust += "Cert:\LocalMachine\$storeName\$($certificate.Thumbprint)"
                        }
                    } finally { $store.Close() }
                }
            }
            & "$env:windir/System32/pnputil.exe" /add-driver "$source/ncm-reference/UsbNcmSample/UsbNcmSample.inf"
            if ($LASTEXITCODE -notin @(0, 3010)) { throw 'Pre-existing package staging failed' }
            $code = Run-Setup -Path $Installer -Arguments ($base + @('/TASKS=trusttestcert', "/LOG=`"$evidence/preexisting-install.log`""))
            if ($code -notin @(0, 3010)) { throw 'Install over a pre-existing package failed' }
            $externalState = Get-Content "$installDir/driver-install-state.json" -Raw | ConvertFrom-Json
            if ($externalState.driver_owned -or @($externalState.added_certificates).Count -ne 0 -or @($externalState.owned_packages).Count -ne 0) {
                throw 'Installer claimed ownership of a pre-existing package or trust'
            }
            Copy-Item "$installDir/driver-install-state.json" "$evidence/preexisting-state.json"
            $code = Run-Setup -Path "$installDir/unins000.exe" -Arguments @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$evidence/preexisting-uninstall.log`"" )
            if ($code -notin @(0, 3010)) { throw 'Pre-existing package uninstall failed' }
            $null = Get-WindowsDriver -Online -Driver $externalState.published_inf
            foreach ($path in $externalTrust) { if (-not (Test-Path $path)) { throw 'Pre-existing certificate was removed' } }
            Write-Host 'Pre-existing Driver Store package and certificate trust preserved'
        } finally {
            if ($externalState) {
                & "$env:windir/System32/pnputil.exe" /delete-driver $externalState.published_inf /uninstall
                if ($LASTEXITCODE -notin @(0, 3010)) { throw 'External test fixture cleanup failed' }
            }
            foreach ($path in $externalTrust) { if (Test-Path $path) { Remove-Item $path -Force } }
        }
    }
    $success = $true
    [ordered]@{ target = $Target; minimum_windows_build = $targetProfile.minimum_windows_build; installer = (Split-Path $Installer -Leaf); sha256 = (Get-FileHash $Installer -Algorithm SHA256).Hash.ToLowerInvariant(); commit = $state.commit; published_inf = $state.published_inf; installed_twice = $true; ownership_mismatch_rejected = $true; preexisting_resources_verified = [bool]$TestConsentFailure; uninstall_verified = $true; certificate_cleanup_verified = $true; hardware_binding_verified = $false } |
        ConvertTo-Json | Set-Content "$evidence/result.json" -Encoding UTF8
    Write-Host 'Actual EXE install, reinstall, Driver Store, uninstall and certificate cleanup verified'
} finally {
    $script:durations | ConvertTo-Json -Depth 5 | Set-Content "$evidence/action-timings.json" -Encoding UTF8
    if (-not $success -and (Test-Path "$installDir/logs")) { Copy-Item "$installDir/logs" "$evidence/failure-driver-logs" -Recurse -Force }
}
