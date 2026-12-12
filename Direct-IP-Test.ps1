# SPDX-License-Identifier: MIT
[CmdletBinding()]
param(
    [string[]]$TargetHost = @('example.com'),
    [string[]]$DirectIPv4 = @(),
    [ValidateRange(1,30)][int]$ConnectTimeout = 5,
    [ValidateRange(2,60)][int]$Timeout = 15,
    [string]$Label = 'Local connection',
    [string]$OutputPath
)
& (Join-Path $PSScriptRoot 'Test-Network.ps1') -Mode 'DirectIP' @PSBoundParameters
