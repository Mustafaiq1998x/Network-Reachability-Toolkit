# Read-only runtime validation of the published package, no upload.
param([Parameter(Mandatory=$true)][string]$Package,[Parameter(Mandatory=$true)][string]$OutputDir)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $Package 'app/Toolkit.psm1') -Force
$report=Invoke-NrtDiagnostic -TargetHost 'example.com' -CheckResolvedIPs -TestPublicDns -ConnectTimeout 4 -Timeout 10
if ($report.Version -ne '0.3.0' -or @($report.Targets).Count -ne 1 -or @($report.PublicDNS).Count -ne 5) {throw 'Unexpected live report'}
if ($report.Targets[0].Host -ne 'example.com') {throw 'Wrong target'}
$folder=Export-NrtReports -Report $report -Destination $OutputDir
if (@(Get-ChildItem -LiteralPath $folder -File).Count -ne 6) {throw 'Export failed'}
$p=Get-Content -LiteralPath (Join-Path $folder 'report.public.json') -Raw | ConvertFrom-Json
if ($p.schema -ne 'nrt-public-v1' -or $p.tool_version -ne '0.3.0' -or $p.PSObject.Properties.Name -contains 'Network') {throw 'Public schema failure'}
Write-Host 'PASS: actual Windows DNS/TCP/TLS/HTTPS and public DNS requests completed; six exports written.'
$p | ConvertTo-Json -Depth 8
$menu= '0' | & powershell.exe -NoProfile -File (Join-Path $Package 'Launch-Toolkit.ps1') -Mode CLI 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {throw ('CLI child process failed: '+$menu)}
if ($menu -notmatch 'Automatic baseline' -or $menu -notmatch 'Custom') {throw 'Interactive menu not shown'}
Write-Host 'PASS: original interactive PowerShell menu opened and exited.'
