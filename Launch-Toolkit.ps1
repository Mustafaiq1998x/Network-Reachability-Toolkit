# SPDX-License-Identifier: MIT
[CmdletBinding()]
param([ValidateSet('Choose','CLI','GUI')][string]$Mode='Choose')
if ($env:OS -ne 'Windows_NT') { throw 'Windows 10 or 11 is required.' }
if ($Mode -eq 'Choose') {
    Write-Host 'NETWORK REACHABILITY TOOLKIT | v0.3.0' -ForegroundColor Cyan
    Write-Host '[1] Graphical interface  [2] Interactive PowerShell  [0] Exit'
    switch (Read-Host 'Select') {
        '1' {$Mode='GUI'}
        '2' {$Mode='CLI'}
        default {return}
    }
}
if ($Mode -eq 'GUI') { & (Join-Path $PSScriptRoot 'app/Toolkit-GUI.ps1') }
else { & (Join-Path $PSScriptRoot 'app/Toolkit-CLI.ps1') }
