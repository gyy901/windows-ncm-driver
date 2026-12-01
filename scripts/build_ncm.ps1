[CmdletBinding()]
param([string]$RepositoryRoot = (Split-Path $PSScriptRoot -Parent))
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path $RepositoryRoot).Path
$source = Join-Path $root 'build/ncm-source'
$logDir = Join-Path $root 'build/logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$kit = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits/10'
$version = '10.0.19041.0'
if (-not (Test-Path "$kit/Include/$version/km/ntddk.h")) {
    $setup = Join-Path $env:RUNNER_TEMP 'wdk19041setup.exe'
    Invoke-WebRequest 'https://go.microsoft.com/fwlink/?linkid=2128854' -OutFile $setup
    if ((Get-AuthenticodeSignature $setup).Status -ne 'Valid') { throw 'Invalid WDK installer signature' }
    $process = Start-Process $setup -ArgumentList '/quiet /norestart /features OptionId.WindowsDriverKitComplete' -Wait -PassThru
    if ($process.ExitCode -notin @(0, 3010)) { throw "WDK install failed: $($process.ExitCode)" }
}
foreach ($path in @("Include/$version/km/ntddk.h", 'Include/wdf/kmdf/1.31/wdf.h', "Include/$version/km/netcx/kmdf/adapter/2.0/netadaptercx.h")) {
    if (-not (Test-Path (Join-Path $kit $path))) { throw "Missing WDK component: $path" }
}
Get-ChildItem "$kit/Include/$version/km/netcx" -Recurse -Filter netadaptercx.h | ForEach-Object { Write-Host $_.FullName }

# Immutable upstream revisions; the 21H2 offline reference remains untouched.
if (Test-Path $source) { throw "Expected clean source directory: $source" }
git clone --no-checkout https://github.com/microsoft/NCM-Driver-for-Windows.git $source
if ($LASTEXITCODE -ne 0) { throw 'NCM clone failed' }
git -C $source checkout --detach 40118f55a0843221f04c8036df8b97fa3512a007
if ($LASTEXITCODE -ne 0) { throw 'NCM checkout failed' }
git -C $source submodule update --init --depth 1
if ($LASTEXITCODE -ne 0) { throw 'DMF checkout failed' }
$dmfCommit = (& git -C "$source/dmf" rev-parse HEAD).Trim()
if ($dmfCommit -ne '38829d0d112d390835f556997d1cc526e0294364') { throw "Unexpected DMF revision: $dmfCommit" }
# The upstream Host INF incorrectly shares the Function catalog name.
$hostInf = Join-Path $source 'host/UsbNcmSample.inf'
$text = [System.IO.File]::ReadAllText($hostInf).Replace('CatalogFile=UsbNcmFnSample.cat', 'CatalogFile=UsbNcmSample.cat')
[System.IO.File]::WriteAllText($hostInf, $text, [System.Text.Encoding]::Unicode)

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
$vs = & $vswhere -latest -products * -requires Microsoft.Component.MSBuild -property installationPath
$msbuild = Join-Path $vs 'MSBuild/Current/Bin/MSBuild.exe'
Compress-Archive -Path "$kit/build/*" -DestinationPath "$logDir/wdk-build-files.zip"
Get-ChildItem "$vs/MSBuild/Microsoft/VC" -Recurse -Filter Toolset.props |
    Where-Object { $_.FullName -match 'WindowsKernelModeDriver10.0' } |
    ForEach-Object { Write-Host $_.FullName; Get-Content $_.FullName | Write-Host }
Write-Host "MSBuild: $msbuild; SDK/WDK: $version; KMDF: 1.31; NetAdapterCx: 2.0"
& $msbuild "$source/usbncm.sln" /m:2 /t:Build /p:Configuration=Release /p:Platform=x64 `
    "/p:WindowsTargetPlatformVersion=$version" "/p:LatestTargetPlatformVersion=$version" `
    "/p:WindowsTargetPlatformMinVersion=$version" /p:TargetVersion=Windows10 `
    /p:KmdfLibraryVersion=1.31 /p:NetAdapterCxVersion=2.0 `
    "/p:WDKContentRoot=$kit\" `
    /p:NetAdapterCxVersionMajor=2 /p:NetAdapterCxVersionMinor=0 `
    /p:DriverSignDigestAlgorithm=SHA256 /p:FileDigestAlgorithm=SHA256 `
    /p:TreatWarningAsError=false /v:minimal "/bl:$logDir/ncm.binlog" "/flp:logfile=$logDir/ncm.log;verbosity=normal"
if ($LASTEXITCODE -ne 0) { throw "NCM MSBuild failed: $LASTEXITCODE" }
Get-ChildItem $source -Recurse -File -Include *.sys,*.inf,*.cat,*.cer | ForEach-Object { Write-Host $_.FullName }
