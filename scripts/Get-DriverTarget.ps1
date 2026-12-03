[CmdletBinding()]
param([ValidateSet('2004', '22h2')][string]$Target = '2004')
$targetProfiles = Get-Content (Join-Path $PSScriptRoot 'windows-targets.json') -Raw | ConvertFrom-Json
$targetProfile = $targetProfiles.PSObject.Properties[$Target].Value
if (-not $targetProfile -or $targetProfile.target -ne $Target) { throw "Unknown Windows target: $Target" }
return $targetProfile
