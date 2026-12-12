# SPDX-License-Identifier: MIT
# Offline checks only: no internet requests, no GUI launch, no automatic uploads.
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
function Assert-Nrt([bool]$Condition,[string]$Message) { if (-not $Condition) {throw $Message} }
$code=@(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {$_.Extension -in @('.ps1','.psm1')})
foreach ($file in $code) {
    $tokens=$null; $errors=$null
    [void][Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
    if (@($errors).Count) { throw ('Parser error in '+$file.Name+': '+(($errors | ForEach-Object {$_.Message}) -join '; ')) }
}
Import-Module (Join-Path $root 'app/Toolkit.psm1') -Force
foreach ($p in @('baseline','rockstar','gaming','social-media','messaging','news','streaming')) {
    $preset=Get-NrtPreset $p
    $targets=@(ConvertTo-NrtTargets $preset.targets)
    Assert-Nrt ($targets.Count -gt 0 -and $targets.Count -le 12) "Invalid preset: $p"
}
Assert-Nrt (@(ConvertTo-NrtTargets 'EXAMPLE.COM,example.com').Count -eq 1) 'Target normalization failed'
$rejected=$false; try {ConvertTo-NrtTargets 'https://example.com/' | Out-Null} catch {$rejected=$true}
Assert-Nrt $rejected 'URL should be rejected'
$rejected=$false; try {ConvertTo-NrtIPs '192.0.2.0/24' | Out-Null} catch {$rejected=$true}
Assert-Nrt $rejected 'IP range should be rejected'
$report=[pscustomobject]@{
    Schema='nrt-local-v2';Version='0.2.0';StartedUTC='2026-12-12T05:54:23Z';Label='private <script>label</script>';Country='IQ';ISP='Example ISP';ASN='AS64500';
    Network=[pscustomobject]@{ManualPublicIP='192.0.2.22';Interfaces=@([pscustomobject]@{Interface='private-adapter';IPv4=@('10.0.0.10');Gateway=@('10.0.0.1')})}
    Targets=@([pscustomobject]@{Host='example.com';DNS='PASS';IPv4=@('192.0.2.1');PeerIP='192.0.2.1';TCP='FAIL';TLS='N/A';HTTP='000';DirectTCP='FAIL';Stage='TCP_NOT_ESTABLISHED';CurlExit=28},[pscustomobject]@{Host='private.local';DNS='PASS';TCP='PASS';TLS='PASS';HTTP='200';Stage='HTTP_RESPONSE'})
    DirectIPv4=@([pscustomobject]@{Address='192.0.2.42';Port=443;TCP='FAIL'});PublicDNS=@([pscustomobject]@{Resolver='Quad9';Address='9.9.9.9';UDP53='PASS';TCP53='PASS';DoHEndpoint='NOT_TESTED'})
}
$public=New-NrtPublicReport $report
$json=$public | ConvertTo-Json -Depth 8
Assert-Nrt (@($public.targets).Count -eq 1) 'Private hostname exclusion failed'
Assert-Nrt ($json -notmatch 'private-adapter|private\.local|private <script>|192\.0\.2\.|10\.0\.0\.') 'Public report leaked private fields'
Assert-Nrt ($json -match 'example\.com' -and $json -match 'AS64500') 'Public report omitted allowed fields'
$temp=Join-Path ([IO.Path]::GetTempPath()) ('nrt-smoke-'+[guid]::NewGuid().ToString('N'))
try {
    $out=Export-NrtReports -Report $report -Destination $temp
    Assert-Nrt (@(Get-ChildItem -LiteralPath $out -File).Count -eq 6) 'Expected six exported files'
    $html=Get-Content -LiteralPath (Join-Path $out 'report.private.html') -Raw
    Assert-Nrt ($html -notmatch '<script>' -and $html -match '&lt;script&gt;') 'HTML escaping failed'
    $saved=Get-Content -LiteralPath (Join-Path $out 'report.public.json') -Raw | ConvertFrom-Json
    Assert-Nrt ($saved.schema -eq 'nrt-public-v1') 'Invalid exported schema'
} finally {if (Test-Path -LiteralPath $temp) {Remove-Item -LiteralPath $temp -Recurse -Force}}
Write-Host "PASS: parsed $($code.Count) PowerShell files; preset, validation, privacy and export smoke checks." -ForegroundColor Green
