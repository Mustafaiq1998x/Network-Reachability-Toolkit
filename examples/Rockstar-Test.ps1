# SPDX-License-Identifier: MIT
[CmdletBinding()]
param(
    [string[]]$DirectIPv4 = @(),
    [ValidateRange(1,30)][int]$ConnectTimeout = 5,
    [ValidateRange(2,60)][int]$Timeout = 15,
    [string]$Label = 'Local connection',
    [string]$OutputPath
)
$hosts = @(
    'www.rockstargames.com',
    'socialclub.rockstargames.com',
    'rgl-prod.ros.rockstargames.com',
    'support.rockstargames.com',
    'gamedownloads.rockstargames.com',
    'www.playstation.com',
    'www.xbox.com',
    'www.google.com'
)
& (Join-Path (Split-Path -Parent $PSScriptRoot) 'Test-Network.ps1') -Mode Full -TargetHost $hosts @PSBoundParameters
