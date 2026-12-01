[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RepositoryRoot,

    [Parameter(Mandatory = $true)]
    [string]$OutputDirectory,

    [string]$Configuration = "Release",
    [string]$Platform = "x64",
    [string]$TargetPlatformVersion = "10.0.19041.0"
)

$ErrorActionPreference = "Stop"

$root = (Resolve-Path $RepositoryRoot).Path
$output = [System.IO.Path]::GetFullPath($OutputDirectory)
$stage = Join-Path $output "stage"
$referenceRoot = Join-Path $root "docs\references\NCM-Driver-for-Windows"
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
$driverDirectory = Join-Path $ncmDirectory "driver"
$infDirectory = Join-Path $ncmDirectory "inf"
$symbolsDirectory = Join-Path $ncmDirectory "symbols"
New-Item -ItemType Directory -Force -Path $driverDirectory, $infDirectory, $symbolsDirectory | Out-Null

$driverFiles = @(
    Get-ChildItem -Path $referenceRoot -Recurse -File -Include *.sys, *.cat |
        Where-Object { $_.FullName -match "\\$Platform\\$Configuration\\" }
)
if ($driverFiles.Count -eq 0) {
    throw "No NCM driver outputs were found under $referenceRoot for $Platform/$Configuration"
}

$symbolFiles = @(
    Get-ChildItem -Path $referenceRoot -Recurse -File -Include *.pdb |
        Where-Object { $_.FullName -match "\\$Platform\\$Configuration\\" }
)

$infFiles = @(Get-ChildItem -Path $referenceRoot -Recurse -File -Filter *.inf)
foreach ($file in $driverFiles) {
    Copy-Item $file.FullName (Join-Path $driverDirectory $file.Name)
}
foreach ($file in $infFiles) {
    Copy-Item $file.FullName (Join-Path $infDirectory $file.Name)
}
foreach ($file in $symbolFiles) {
    Copy-Item $file.FullName (Join-Path $symbolsDirectory $file.Name)
}

$commit = (& git -C $root rev-parse HEAD).Trim()
$manifest = [ordered]@{
    project = "windows-ncm-driver"
    target_os = "Windows 10 version 2004"
    target_platform_version = $TargetPlatformVersion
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

$archiveName = "windows-ncm-driver-windows10-2004-$Platform-$Configuration.zip"
$archivePath = Join-Path $output $archiveName
Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $archivePath -CompressionLevel Optimal

$archiveHash = (Get-FileHash $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
$releaseManifest = [ordered]@{
    archive = $archiveName
    sha256 = $archiveHash
    bytes = (Get-Item $archivePath).Length
    target_os = "Windows 10 version 2004"
    target_platform_version = $TargetPlatformVersion
    configuration = $Configuration
    platform = $Platform
    commit = $commit
}
$releaseManifest | ConvertTo-Json -Depth 8 | Set-Content -Path (Join-Path $output "release-manifest.json") -Encoding UTF8

Write-Host "Packaged archive: $archivePath"
Write-Host "Archive SHA-256: $archiveHash"
Write-Host "NCM driver outputs: $($driverFiles.Count)"
