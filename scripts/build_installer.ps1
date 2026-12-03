[CmdletBinding()]
param([string]$RepositoryRoot = (Split-Path $PSScriptRoot -Parent),
      [ValidateSet('2004', '22h2')][string]$Target = '2004')
$ErrorActionPreference = 'Stop'
$targetProfile = & (Join-Path $PSScriptRoot 'Get-DriverTarget.ps1') -Target $Target
$root = (Resolve-Path $RepositoryRoot).Path
$tools = Join-Path $root 'build/tools/inno'
$download = Join-Path $env:RUNNER_TEMP 'innosetup-6.7.4.exe'
Invoke-WebRequest 'https://github.com/jrsoftware/issrc/releases/download/is-6_7_4/innosetup-6.7.4.exe' -OutFile $download
$expected = 'a549929319f9120716677c685535ca4671e4b937b5fdc87e2585f32d8eb30e8c'
if ((Get-FileHash $download -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expected) { throw 'Inno Setup compiler download hash mismatch' }
$process = Start-Process $download -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', "/DIR=`"$tools`"") -Wait -PassThru
if ($process.ExitCode -ne 0) { throw "Inno Setup installation failed: $($process.ExitCode)" }
$compiler = Join-Path $tools 'ISCC.exe'
$dist = Join-Path $root 'dist'
$notice = [System.IO.File]::ReadAllText((Join-Path $root 'installer/INSTALLER-NOTICE.txt'))
$noticePath = Join-Path $root 'build/INSTALLER-NOTICE.txt'
$notice.Replace('@TARGET_LABEL@', $targetProfile.version_label).Replace('@MINIMUM_BUILD@', [string]$targetProfile.minimum_windows_build) |
    Set-Content $noticePath -Encoding UTF8
$definitions = @("/DPayloadDir=$dist/stage", "/DOutputDir=$dist", '/DBuildVersion=1.0.0',
    "/DTargetLabel=$($targetProfile.version_label)", "/DMinimumBuild=$($targetProfile.minimum_windows_build)",
    "/DTargetAppId=$($targetProfile.app_id)", "/DInstallDirectory=$($targetProfile.install_directory)",
    "/DOutputStem=$($targetProfile.artifact_stem)", "/DNoticeFile=$noticePath")
& $compiler @definitions (Join-Path $root 'installer/windows-ncm-driver.iss')
if ($LASTEXITCODE -ne 0) { throw "Installer compilation failed: $LASTEXITCODE" }
$exe = Get-Item (Join-Path $dist "$($targetProfile.artifact_stem)-x64-Setup.exe")
$manifestFile = Join-Path $dist 'release-manifest.json'
$manifest = Get-Content $manifestFile -Raw | ConvertFrom-Json
if ($manifest.target -ne $Target) { throw 'Installer payload target mismatch' }
$metadata = [ordered]@{
    filename = $exe.Name
    sha256 = (Get-FileHash $exe.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    bytes = $exe.Length
    format = 'Inno Setup 6.7.4'
    bootstrap_architecture = 'x86'
    payload_architecture = 'x64'
    target = $Target
    minimum_windows_build = $targetProfile.minimum_windows_build
    language = 'zh-CN'
    signing = 'unsigned-installer; test-signed-driver'
}
$manifest | Add-Member -NotePropertyName installer -NotePropertyValue $metadata -Force
$manifest | ConvertTo-Json -Depth 8 | Set-Content $manifestFile -Encoding UTF8
Write-Host "Installer: $($exe.FullName); SHA256: $($metadata.sha256)"
