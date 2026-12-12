# SPDX-License-Identifier: MIT
param([hashtable]$Options)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'Toolkit.psm1') -Force
Invoke-NrtDiagnostic @Options
