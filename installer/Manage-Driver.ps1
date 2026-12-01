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
# An Inno child can inherit a PowerShell 7 module path from Actions. Select the
# inbox Windows PowerShell modules explicitly; users need no PowerShell 7 install.
$env:PSModulePath = "$PSHOME\Modules;$([Environment]::GetEnvironmentVariable('PSModulePath', 'Machine'))"
foreach ($name in @('Microsoft.PowerShell.Utility', 'Microsoft.PowerShell.Management', 'Microsoft.PowerShell.Security', 'Dism')) {
    Import-Module (Join-Path $PSHOME "Modules/$name") -ErrorAction Stop
}
Write-Host "Driver backend: PowerShell $($PSVersionTable.PSVersion), x64=$([Environment]::Is64BitProcess)"
$pnputil = Join-Path $env:windir 'System32/pnputil.exe'
$added = @()
$before = $null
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
function Remove-OwnedPackage($entry) {
    if ($entry.published_inf -notmatch '^oem\d+\.inf$') { throw 'Invalid recorded OEM INF name' }
    $driver = @(Get-WindowsDriver -Online -All | Where-Object { $_.Driver -eq $entry.published_inf })
    if ($driver.Count -eq 0) { return 0 }
    if ((Split-Path $driver[0].OriginalFileName -Leaf) -ine 'UsbNcmSample.inf' -or
        (Get-FileHash $driver[0].OriginalFileName -Algorithm SHA256).Hash.ToLowerInvariant() -ne $entry.inf_sha256) {
        throw 'Driver Store identity differs from the recorded package; refusing removal'
    }
    $result = Invoke-PnpUtil -Arguments @('/delete-driver', $entry.published_inf, '/uninstall')
    if (@(Get-WindowsDriver -Online -All | Where-Object { $_.Driver -eq $entry.published_inf }).Count -ne 0) {
        throw 'Driver package still present after removal'
    }
    return $result
}

try {
    if (-not [Environment]::Is64BitProcess -or [Environment]::OSVersion.Version.Build -lt 19041) {
        throw 'Windows 10 build 19041 or later, x64 PowerShell, is required'
    }
    if ($Action -eq 'Uninstall') {
        if (-not $state) {
            Write-Host 'No ownership record: preserving all Driver Store packages and certificate trust'
            Stop-Transcript | Out-Null
            exit 0
        }
        foreach ($entry in $state.owned_packages) {
            $result = Remove-OwnedPackage $entry
            if ($result -eq 3010) { $code = 3010 }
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
        $owned = $before.Count -eq 0 -or ($state -and $packages[0].Driver -in @($state.owned_packages.published_inf))
        $ownedPackages = @()
        if ($state) { $ownedPackages = @($state.owned_packages) }
        $infHash = (Get-FileHash $inf -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($owned -and $packages[0].Driver -notin $ownedPackages.published_inf) {
            $ownedPackages += [pscustomobject]@{ published_inf = $packages[0].Driver; inf_sha256 = $infHash }
        }
        [ordered]@{
            commit = $manifest.commit
            published_inf = $packages[0].Driver
            original_inf = $packages[0].OriginalFileName
            inf_sha256 = $infHash
            driver_owned = [bool]$owned
            owned_packages = @($ownedPackages)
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
        $rollbackOk = $true
        if ($null -ne $before -and $before.Count -eq 0) {
            try {
                foreach ($package in @(Find-Package)) {
                    $null = Remove-OwnedPackage ([pscustomobject]@{ published_inf = $package.Driver; inf_sha256 = (Get-FileHash $inf -Algorithm SHA256).Hash.ToLowerInvariant() })
                }
            } catch { $rollbackOk = $false; Write-Host "Rollback could not remove staged package: $($_.Exception.Message)" }
        }
        # Restore only newly added certificate trust; retain an earlier install's ownership.
        $previous = @(); if ($state) { $previous = @($state.added_certificates | ForEach-Object { "$($_.store)/$($_.thumbprint)" }) }
        if ($rollbackOk) { Remove-Certificates @($added | Where-Object { "$($_.store)/$($_.thumbprint)" -notin $previous }) }
    }
    Stop-Transcript | Out-Null
    exit 1
}
