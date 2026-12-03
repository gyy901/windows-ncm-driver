[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RepositoryRoot,

    [Parameter(Mandatory = $true)]
    [string]$OutputDirectory,

    [string]$Configuration = "Release",
    [string]$Platform = "x64",
    [string]$TargetPlatformVersion = "10.0.19041.0",
    [ValidateSet('2004', '22h2')][string]$Target = '2004'
)

$ErrorActionPreference = "Stop"

$devicePolicy = Get-Content (Join-Path $PSScriptRoot 'beeone-device.json') -Raw | ConvertFrom-Json
$targetProfile = & (Join-Path $PSScriptRoot 'Get-DriverTarget.ps1') -Target $Target
if ($TargetPlatformVersion -ne $targetProfile.target_platform_version) { throw 'Target SDK differs from target profile' }
$root = (Resolve-Path $RepositoryRoot).Path
$output = [System.IO.Path]::GetFullPath($OutputDirectory)
$stage = Join-Path $output "stage"
$referenceRoot = Join-Path $root "build\ncm-source"
$detectorPath = Join-Path $root "build\src\beeone-detector\$Configuration\beeone-detector.exe"

if (Test-Path $output) {
    Remove-Item -Recurse -Force $output
}
New-Item -ItemType Directory -Force -Path $stage | Out-Null

if (-not (Test-Path $detectorPath)) {
    throw "BEEONE detector output not found: $detectorPath"
}

$detectorDirectory = Join-Path $stage "beeone-detector"
New-Item -ItemType Directory -Force -Path $detectorDirectory | Out-Null
Copy-Item $detectorPath (Join-Path $detectorDirectory "beeone-detector.exe")

$ncmDirectory = Join-Path $stage "ncm-reference"
New-Item -ItemType Directory -Force -Path $ncmDirectory | Out-Null
$driverFiles = @()
foreach ($name in @('UsbNcmSample')) {
    $candidates = @(Get-ChildItem $referenceRoot -Recurse -File -Filter "$name.sys" |
        Where-Object { (Test-Path (Join-Path $_.DirectoryName "$name.inf")) -and (Test-Path (Join-Path $_.DirectoryName "$name.cat")) } |
        Sort-Object FullName)
    if ($candidates.Count -eq 0) { throw "No complete SYS/INF/CAT package found for $name" }
    $package = Join-Path $ncmDirectory $name
    New-Item -ItemType Directory -Force -Path $package | Out-Null
    foreach ($extension in @('sys', 'inf', 'cat')) {
        $file = Join-Path $candidates[0].DirectoryName "$name.$extension"
        Copy-Item $file (Join-Path $package "$name.$extension")
        $driverFiles += Get-Item $file
    }
    $infText = [System.IO.File]::ReadAllText((Join-Path $package "$name.inf"))
    if ($infText -match '\$ARCH\$|\$KMDFVERSION\$' -or $infText -notmatch 'KmdfLibraryVersion\s*=\s*1\.31') {
        throw "INF was not stamped for KMDF 1.31: $name"
    }
    if ($infText -notmatch '(?im)^DriverVer\s*=\s*\d' -or
        $infText -notmatch "(?im)^CatalogFile\s*=\s*$name\.cat\s*$" -or $infText -notmatch 'NTamd64') {
        throw "Invalid stamped x64 INF metadata: $name"
    }
    if ($infText -notmatch ('(?im)^\[Standard\.' + [regex]::Escape($targetProfile.inf_models) + '\]\s*$')) {
        throw "INF OS decoration does not match target $Target"
    }
    Get-ChildItem $referenceRoot -Recurse -Filter "$name.pdb" | Select-Object -First 1 | Copy-Item -Destination $package
}
$certificates = @(Get-ChildItem $referenceRoot -Recurse -File -Filter '*.cer')
if ($certificates.Count -eq 0) { throw 'No public test signing certificate was generated' }
$certDir = Join-Path $ncmDirectory 'certificates'
New-Item -ItemType Directory -Force $certDir | Out-Null
$thumbprints = @($certificates | ForEach-Object {
    $certificate = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($_.FullName)
    Copy-Item $_.FullName (Join-Path $certDir "$($certificate.Thumbprint).cer")
    $certificate.Thumbprint
})
foreach ($file in $driverFiles | Where-Object { $_.Extension -in @('.sys', '.cat') }) {
    $signature = Get-AuthenticodeSignature $file.FullName
    if (-not $signature.SignerCertificate -or $signature.SignerCertificate.Thumbprint -notin $thumbprints -or
        $signature.Status -eq 'HashMismatch') { throw "Missing or mismatched test signature: $($file.Name)" }
    Write-Host "Test signature: $($file.Name) $($signature.Status) $($signature.SignerCertificate.Thumbprint)"
}
# Trust public build certificates only for verification, then restore the store.
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'Automatic test certificate trust is restricted to disposable GitHub Actions runners' }
$store = [System.Security.Cryptography.X509Certificates.X509Store]::new('Root', 'LocalMachine')
$store.Open('ReadWrite')
$temporaryRoots = @()
try {
    foreach ($file in Get-ChildItem $certDir -Filter '*.cer') {
        $certificate = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($file.FullName)
        if ($store.Certificates.Find('FindByThumbprint', $certificate.Thumbprint, $false).Count -eq 0) {
            Write-Host "Temporarily trusting build certificate: $($certificate.Thumbprint)"
            $store.Add($certificate)
            $temporaryRoots += $certificate
            Write-Host 'Temporary certificate trust ready'
        }
    }
    $signTool = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits/10/bin/10.0.26100.0/x64/signtool.exe'
    foreach ($file in $driverFiles | Where-Object { $_.Extension -in @('.sys', '.cat') }) {
        Write-Host "Verifying signature integrity: $($file.Name)"
        & $signTool verify /pa /v $file.FullName
        if ($LASTEXITCODE -ne 0) { throw "Test signature verification failed: $($file.Name)" }
    }
    $package = Join-Path $ncmDirectory 'UsbNcmSample'
    & $signTool verify /pa /c "$package/UsbNcmSample.cat" "$package/UsbNcmSample.sys"
    if ($LASTEXITCODE -ne 0) { throw 'Driver does not match the signed catalog' }
} finally {
    foreach ($certificate in $temporaryRoots) { $store.Remove($certificate) }
    $store.Close()
}
Copy-Item (Join-Path $referenceRoot 'LICENSE') (Join-Path $ncmDirectory 'LICENSE-NCM.txt')
Copy-Item (Join-Path $referenceRoot 'dmf/LICENSE') (Join-Path $ncmDirectory 'LICENSE-DMF.txt')
$readme = [System.IO.File]::ReadAllText((Join-Path $root 'scripts/DRIVER-PACKAGE-README.txt'))
$readme = $readme.Replace('@TARGET_OS@', $targetProfile.target_os).Replace('@MINIMUM_BUILD@', [string]$targetProfile.minimum_windows_build)
$readme | Set-Content (Join-Path $stage 'README.txt') -Encoding UTF8

$commit = (& git -C $root rev-parse HEAD).Trim()
$manifest = [ordered]@{
    project = "windows-ncm-driver"
    beeone_match_policy = $devicePolicy.revision
    beeone_hardware_ids = @($devicePolicy.hardware_ids)
    target = $Target
    target_os = $targetProfile.target_os
    minimum_windows_build = $targetProfile.minimum_windows_build
    inf_models = $targetProfile.inf_models
    target_platform_version = $TargetPlatformVersion
    kmdf_version = "1.31"
    netadaptercx_version = "2.0"
    signing = "test-signed"
    ncm_source_commit = $targetProfile.ncm_source_commit
    dmf_source_commit = $targetProfile.dmf_source_commit
    configuration = $Configuration
    platform = $Platform
    commit = $commit
    built_at_utc = (Get-Date).ToUniversalTime().ToString("o")
    files = @(
        Get-ChildItem -Path $stage -Recurse -File | ForEach-Object {
            $relative = $_.FullName.Substring($stage.Length + 1).Replace("\", "/")
            [ordered]@{
                path = $relative
                sha256 = (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
                bytes = $_.Length
            }
        }
    )
}
$manifestPath = Join-Path $stage "manifest.json"
$manifest | ConvertTo-Json -Depth 8 | Set-Content -Path $manifestPath -Encoding UTF8

$archiveName = "$($targetProfile.artifact_stem)-$Platform-$Configuration.zip"
$archivePath = Join-Path $output $archiveName
Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $archivePath -CompressionLevel Optimal

$archiveHash = (Get-FileHash $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
$releaseManifest = [ordered]@{
    archive = $archiveName
    sha256 = $archiveHash
    bytes = (Get-Item $archivePath).Length
    beeone_match_policy = $devicePolicy.revision
    beeone_hardware_ids = @($devicePolicy.hardware_ids)
    target = $Target
    target_os = $targetProfile.target_os
    minimum_windows_build = $targetProfile.minimum_windows_build
    inf_models = $targetProfile.inf_models
    target_platform_version = $TargetPlatformVersion
    kmdf_version = "1.31"
    netadaptercx_version = "2.0"
    signing = "test-signed"
    ncm_source_commit = $targetProfile.ncm_source_commit
    dmf_source_commit = $targetProfile.dmf_source_commit
    configuration = $Configuration
    platform = $Platform
    commit = $commit
}
$releaseManifest | ConvertTo-Json -Depth 8 | Set-Content -Path (Join-Path $output "release-manifest.json") -Encoding UTF8

Write-Host "Packaged archive: $archivePath"
Write-Host "Archive SHA-256: $archiveHash"
Write-Host "NCM driver outputs: $($driverFiles.Count)"
