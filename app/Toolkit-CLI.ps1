# SPDX-License-Identifier: MIT
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'Toolkit.psm1') -Force
$last=$null
function Read-NrtYes([string]$Question) { return ((Read-Host "$Question [y/N]") -match '^(y|yes)$') }
function Read-NrtMetadata {
    $meta=@{Country=(Read-Host 'Country code (optional)');ISP=(Read-Host 'ISP (optional)');ASN=(Read-Host 'ASN (optional)');Label=(Read-Host 'Local report label (optional)')}
    if (-not $meta.Label) { $meta.Label='Local connection' }
    $meta.IncludeLocalNetwork=Read-NrtYes 'Include private interface, local IP, gateway and system DNS in local report?'
    if ($meta.IncludeLocalNetwork) { $meta.ManualPublicIP=Read-Host 'Public IP, only if you already know it (optional, local only)' }
    return $meta
}
while ($true) {
    Write-Host '' 
    Write-Host 'NETWORK REACHABILITY TOOLKIT | v0.3.0' -ForegroundColor Cyan
    Write-Host 'Mustafa Hasan (@Mustafaiq1998x) | No network changes or automatic uploads'
    Write-Host '[1] Automatic baseline  [2] Preset  [3] Custom  [4] Public DNS only'
    Write-Host '[5] Show last result    [6] Export reports  [7] Review and share  [0] Exit'
    $choice=Read-Host 'Select'
    try {
        if ($choice -eq '0') { return }
        if ($choice -in @('1','2','3','4')) {
            $o=Read-NrtMetadata
            $o.TargetHost=@(); $o.DirectIPv4=@(); $o.CheckResolvedIPs=$false; $o.TestPublicDns=$false
            switch ($choice) {
                '1' {$o.TargetHost=@((Get-NrtPreset baseline).targets); $o.CheckResolvedIPs=$true; $o.TestPublicDns=$true}
                '2' {
                    Write-Host 'baseline / rockstar / gaming / social-media / messaging / news / streaming'
                    $preset=Get-NrtPreset -Name (Read-Host 'Preset')
                    $o.TargetHost=@($preset.targets); $o.CheckResolvedIPs=$true; $o.TestPublicDns=Read-NrtYes 'Also check public DNS?'
                }
                '3' {
                    $o.TargetHost=@(ConvertTo-NrtTargets (Read-Host 'Hostnames, separated by spaces or commas (optional)'))
                    $o.DirectIPv4=@(ConvertTo-NrtIPs (Read-Host 'Individual IPv4 addresses for TCP 443 (optional)'))
                    $o.CheckResolvedIPs=Read-NrtYes 'Check first resolved IPv4 directly?'
                    $o.TestPublicDns=Read-NrtYes 'Check public DNS?'
                }
                '4' {$o.TestPublicDns=$true}
            }
            if ($o.TestPublicDns) { $o.TestDoh=Read-NrtYes 'Also check HTTPS reachability of public DNS endpoints? (not a DNS-over-HTTPS query)' }
            Write-Host ('Targets: '+($o.TargetHost -join ', '))
            Write-Host ('Explicit IPv4: '+($o.DirectIPv4 -join ', '))
            Write-Host "Public DNS checks: $($o.TestPublicDns)"
            if (-not (Read-NrtYes 'Start these one-off network requests?')) {continue}
            Write-Host 'Running bounded diagnostics...' -ForegroundColor Cyan
            $last=Invoke-NrtDiagnostic @o
            Write-Host (ConvertTo-NrtText $last)
        } elseif ($choice -in @('5','6','7')) {
            if ($null -eq $last) { Write-Host 'Run a test first.'; continue }
            if ($choice -eq '5') { Write-Host (ConvertTo-NrtText $last) }
            elseif ($choice -eq '6') {
                $destination=Read-Host 'Export parent folder (Enter for Documents/NRT-Reports)'
                $saved=if ($destination) {Export-NrtReports -Report $last -Destination $destination} else {Export-NrtReports -Report $last}
                Write-Host "Saved: $saved"
            } else {
                $preview=ConvertTo-NrtPublicMarkdown (New-NrtPublicReport $last)
                Write-Host $preview
                Write-Warning 'GitHub issues are public and associated with your GitHub account. Hostnames and optional country/ISP/ASN are included. Do not share sensitive targets or identity information.'
                if (Read-NrtYes 'I reviewed the exact text. Copy it and open the GitHub issue form?') { Open-NrtSubmission -ReviewedMarkdown $preview; Write-Host 'Paste into the issue and submit yourself. Nothing was posted automatically.' }
            }
        }
    } catch { Write-Warning $_.Exception.Message }
}
