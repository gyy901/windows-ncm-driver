[CmdletBinding()]
param([ValidateSet('Install', 'Uninstall')][string]$Action = 'Install')
$ErrorActionPreference = 'Stop'
$app = Split-Path $PSScriptRoot -Parent
$payload = Join-Path $app 'payload'
$inf = Join-Path $payload 'ncm-reference/UsbNcmSample/UsbNcmSample.inf'
$stateFile = Join-Path $app 'driver-install-state.json'
$logDir = Join-Path $app 'logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
Start-Transcript -Path (Join-Path $logDir "$Action.log") -Append | Out-Null
$pnputil = Join-Path $env:windir 'System32/pnputil.exe'
$added = @()
$state = $null
if (Test-Path $stateFile) { $state = Get-Content $stateFile -Raw | ConvertFrom-Json }

function Find-Package {
    $hash = (Get-FileHash $inf -Algorithm SHA256).Hash
    @(Get-WindowsDriver -Online -All | Where-Object {
        (Split-Path $_.OriginalFileName -Leaf) -ieq 'UsbNcmSample.inf' -and
        (Test-Path $_.OriginalFileName) -and
        (Get-FileHash $_.OriginalFileName -Algorithm SHA256).Hash -eq $hash
    })
}
function Remove-Certificates($entries) {
    foreach ($entry in $entries) {
        $path = "Cert:\LocalMachine\$($entry.store)\$($entry.thumbprint)"
        if (Test-Path $path) { Remove-Item $path -Force; Write-Host "Removed owned certificate $path" }
    }
}
function Invoke-PnpUtil([string[]]$Arguments) {
    Write-Host "PnPUtil: $($Arguments -join ' ')"
    & $pnputil @Arguments | Out-Host
    $code = $LASTEXITCODE
    if ($code -notin @(0, 3010)) { throw "PnPUtil failed with exit code $code" }
    return $code
}

try {
    if (-not [Environment]::Is64BitProcess -or [Environment]::OSVersion.Version.Build -lt 19041) {
        throw 'Windows 10 build 19041 or later, x64 PowerShell, is required'
    }
    if ($Action -eq 'Uninstall') {
        if (-not $state) { throw 'Missing driver installation ownership record; refusing removal' }
        if ($state.driver_owned) {
            $packages = @(Find-Package)
            if ($packages.Count -gt 0) {
                if ($state.published_inf -notmatch '^oem\d+\.inf$' -or $state.published_inf -notin $packages.Driver) {
                    throw 'Driver Store identity differs from the recorded package; refusing removal'
                }
                $code = Invoke-PnpUtil -Arguments @('/delete-driver', $state.published_inf, '/uninstall')
                if (@(Find-Package).Count -ne 0) { throw 'Driver package still present after removal' }
            }
        }
        Remove-Certificates $state.added_certificates
        Write-Host 'Driver removal verified; pre-existing packages and certificates preserved'
    } else {
        # Validate the embedded payload before making any system changes.
        $manifest = Get-Content (Join-Path $payload 'manifest.json') -Raw | ConvertFrom-Json
        foreach ($file in $manifest.files) {
            $path = Join-Path $payload $file.path
            if (-not (Test-Path $path) -or (Get-Item $path).Length -ne $file.bytes -or
                (Get-FileHash $path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $file.sha256) {
                throw "Payload integrity check failed: $($file.path)"
            }
        }
        $before = @(Find-Package)
        $added = @()
        if ($state) { $added = @($state.added_certificates) }
        foreach ($file in Get-ChildItem (Join-Path $payload 'ncm-reference/certificates') -Filter '*.cer') {
            $cert = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($file.FullName)
            foreach ($storeName in @('Root', 'TrustedPublisher')) {
                $store = [System.Security.Cryptography.X509Certificates.X509Store]::new($storeName, 'LocalMachine')
                $store.Open('ReadWrite')
                try {
                    if ($store.Certificates.Find('FindByThumbprint', $cert.Thumbprint, $false).Count -eq 0) {
                        Write-Host "Trusting explicitly selected test certificate in $storeName : $($cert.Thumbprint)"
                        $store.Add($cert)
                        $added += [pscustomobject]@{ store = $storeName; thumbprint = $cert.Thumbprint }
                    }
                } finally { $store.Close() }
            }
        }
        $code = Invoke-PnpUtil -Arguments @('/add-driver', $inf, '/install')
        $packages = @(Find-Package)
        if ($packages.Count -ne 1) { throw "Expected one verified Driver Store package, got $($packages.Count)" }
        $owned = $before.Count -eq 0 -or ($state -and $state.driver_owned)
        [ordered]@{
            commit = $manifest.commit
            published_inf = $packages[0].Driver
            original_inf = $packages[0].OriginalFileName
            inf_sha256 = (Get-FileHash $inf -Algorithm SHA256).Hash.ToLowerInvariant()
            driver_owned = [bool]$owned
            added_certificates = @($added)
            driver_store_verified = $true
            hardware_binding_verified = $false
            reboot_required = $code -eq 3010
            pnputil_exit_code = $code
        } | ConvertTo-Json -Depth 6 | Set-Content $stateFile -Encoding UTF8
        Write-Host "Driver Store verified: $($packages[0].Driver). Hardware binding requires a matching device."
    }
    Stop-Transcript | Out-Null
    if ($code -eq 3010) { exit 3010 }
    exit 0
} catch {
    Write-Host "ERROR: $($_.Exception.Message)"
    if ($Action -eq 'Install') {
        # Restore only newly added certificate trust; retain an earlier install's ownership.
        $previous = @(); if ($state) { $previous = @($state.added_certificates | ForEach-Object { "$($_.store)/$($_.thumbprint)" }) }
        Remove-Certificates @($added | Where-Object { "$($_.store)/$($_.thumbprint)" -notin $previous })
    }
    Stop-Transcript | Out-Null
    exit 1
}
