[CmdletBinding()]
param([string]$RepositoryRoot = (Split-Path $PSScriptRoot -Parent),
      [ValidateSet('2004', '22h2')][string]$Target = '2004')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path $RepositoryRoot).Path
$source = Join-Path $root 'build/ncm-source'
$logDir = Join-Path $root 'build/logs'
New-Item -ItemType Directory -Force $logDir | Out-Null
$kit = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits/10'
$targetProfile = & (Join-Path $PSScriptRoot 'Get-DriverTarget.ps1') -Target $Target
$targetProfile | ConvertTo-Json | Set-Content (Join-Path $logDir 'target-profile.json') -Encoding UTF8
$version = $targetProfile.target_platform_version
Write-Host "Build target: $($targetProfile.target_os); minimum OS build: $($targetProfile.minimum_windows_build); compile API baseline: $version"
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
git -C $source checkout --detach $targetProfile.ncm_source_commit
if ($LASTEXITCODE -ne 0) { throw 'NCM checkout failed' }
git -C $source submodule update --init --depth 1
if ($LASTEXITCODE -ne 0) { throw 'DMF checkout failed' }
$dmfCommit = (& git -C "$source/dmf" rev-parse HEAD).Trim()
if ($dmfCommit -ne $targetProfile.dmf_source_commit) { throw "Unexpected DMF revision: $dmfCommit" }
# The upstream Host INF incorrectly shares the Function catalog name.
$hostInf = Join-Path $source 'host/UsbNcmSample.inf'
$text = [System.IO.File]::ReadAllText($hostInf).Replace('CatalogFile=UsbNcmFnSample.cat', 'CatalogFile=UsbNcmSample.cat')
if ($Target -eq '22h2') {
    # Restrict this package to OS build 19045+, before StampInf/Inf2Cat/signing.
    if ($text -notmatch 'NT\$ARCH\$') { throw 'Upstream INF Models template changed' }
    $text = $text.Replace('NT$ARCH$', $targetProfile.inf_models.Replace('amd64', '$ARCH$'))
}
[System.IO.File]::WriteAllText($hostInf, $text, [System.Text.Encoding]::Unicode)
$hostProject = Join-Path $source 'projects/host/host.vcxproj'
$text = [regex]::Replace([System.IO.File]::ReadAllText($hostProject), '</Project>\s*$', '<ItemDefinitionGroup><DriverSign><FileDigestAlgorithm>SHA256</FileDigestAlgorithm></DriverSign></ItemDefinitionGroup></Project>')
[System.IO.File]::WriteAllText($hostProject, $text, [System.Text.Encoding]::UTF8)

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
$vs = & $vswhere -latest -products * -requires Microsoft.Component.MSBuild -property installationPath
$msbuild = Join-Path $vs 'MSBuild/Current/Bin/MSBuild.exe'
# VS2022 integration rules come from the preinstalled kit. All driver headers,
# libraries below still target the installed 19041 kit.
if (-not (Test-Path "$kit/build/10.0.26100.0/WindowsDriver.Default.props")) { throw 'Missing VS2022 WDK integration rules' }
Write-Host "MSBuild: $msbuild; SDK/WDK: $version; KMDF: 1.31; NetAdapterCx: 2.0"
$properties = @(
    '/p:Configuration=Release', '/p:Platform=x64',
    "/p:WindowsTargetPlatformVersion=$version", "/p:LatestTargetPlatformVersion=$version",
    "/p:WindowsTargetPlatformMinVersion=$version", '/p:TargetVersion=Windows10',
    '/p:WDKBuildFolder=10.0.26100.0', "/p:WDKBinRoot=$kit/bin/10.0.26100.0", '/p:KmdfVersion=1.31', "/p:WDKContentRoot=$kit/",
    '/p:NETADAPTER_VERSION_MAJOR=2', '/p:NETADAPTER_VERSION_MINOR=0',
    '/p:SkipPackageVerification=true', '/p:TreatWarningAsError=false'
)
foreach ($project in @('host')) {
    $evaluated = & $msbuild "$source/projects/$project/$project.vcxproj" @properties "/p:SolutionDir=$source/" `
        /nologo /v:quiet /getProperty:WindowsTargetPlatformVersion,KmdfVersion,NETADAPTER_VERSION_MAJOR,NETADAPTER_VERSION_MINOR,NETADAPTER_INC_PATH,NETADAPTER_LIB_PATH,DDK_INC_PATH
    if ($LASTEXITCODE -ne 0) { throw "Failed to evaluate $project framework properties" }
    $evaluated | Set-Content "$logDir/$project-framework.json"
    Write-Host ($evaluated -join "`n")
    $p = ($evaluated -join "`n" | ConvertFrom-Json).Properties
    if ($p.WindowsTargetPlatformVersion -ne $version -or $p.KmdfVersion -ne '1.31' -or
        $p.NETADAPTER_VERSION_MAJOR -ne '2' -or $p.NETADAPTER_VERSION_MINOR -ne '0' -or
        $p.NETADAPTER_INC_PATH -notmatch '19041.*adapter\\2\.0' -or $p.DDK_INC_PATH -notmatch '19041') {
        throw "Unexpected evaluated Windows $Target framework configuration: $project"
    }
}
& $msbuild "$source/usbncm.sln" @properties /m:2 /t:host /v:minimal `
    "/bl:$logDir/ncm.binlog" "/flp:logfile=$logDir/ncm.log;verbosity=normal"
if ($LASTEXITCODE -ne 0) { throw "NCM MSBuild failed: $LASTEXITCODE" }
$infVerifiers = @(Get-ChildItem "$kit/tools" -Recurse -Filter InfVerif.exe |
    Where-Object { $_.FullName -match '[\\/]x64[\\/]' } | Sort-Object FullName)
if ($infVerifiers.Count -eq 0) { throw 'InfVerif CLI was not found' }
$infVerifier = $infVerifiers[0].FullName
$generatedInf = Join-Path $source 'x64/Release/host/UsbNcmSample.inf'
Write-Host "Explicit INF verification: $infVerifier $generatedInf"
& $infVerifier /v $generatedInf 2>&1 | Tee-Object "$logDir/infverif.log"
if ($LASTEXITCODE -ne 0) { throw "InfVerif validation failed: $LASTEXITCODE" }
Get-ChildItem $source -Recurse -File -Include *.sys,*.inf,*.cat,*.cer | ForEach-Object { Write-Host $_.FullName }
