# SPDX-License-Identifier: MIT
# Build the native .NET Framework Windows launcher and portable release archive.
[CmdletBinding()]
param([string]$Destination)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$version='0.3.0'
if (-not $Destination) {$Destination=Join-Path $root 'dist'}
$Destination=[IO.Path]::GetFullPath($Destination)
[void](New-Item -ItemType Directory -Force -Path $Destination)
$work=Join-Path ([IO.Path]::GetTempPath()) ('nrt-build-'+[guid]::NewGuid().ToString('N'))
$stage=Join-Path $work 'source'
[void](New-Item -ItemType Directory -Force -Path $stage)
try {
    foreach ($name in @('Launch-Toolkit.ps1','Launch-Toolkit.cmd','app','presets','README.md','README.ar.md','LICENSE','examples','docs','Full-Test.ps1','DNS-Test.ps1','TCP-Test.ps1','TLS-Test.ps1','HTTPS-Test.ps1','Direct-IP-Test.ps1','Test-Network.ps1','portable','assets','CHANGELOG.md')) {
        Copy-Item -LiteralPath (Join-Path $root $name) -Destination $stage -Recurse -Force
    }
    # Explicit file-entry names use forward slashes for cross-platform ZIP readers.
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $payload=Join-Path $work 'payload.zip'
    [IO.Compression.ZipFile]::CreateFromDirectory($stage,$payload,[IO.Compression.CompressionLevel]::Optimal,$false)
    $csc=Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
    if (-not (Test-Path -LiteralPath $csc)) {throw 'The Windows .NET Framework C# compiler is unavailable.'}
    $exe=Join-Path $Destination "Network-Reachability-Toolkit-$version.exe"
    & $csc /nologo /target:winexe /platform:anycpu /optimize+ /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll "/resource:$payload,NRT.Payload.zip" "/out:$exe" (Join-Path $PSScriptRoot 'Launcher.cs')
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exe)) {throw 'C# launcher compilation failed.'}
    $check=Start-Process -FilePath $exe -ArgumentList '--self-test' -Wait -PassThru
    if ($check.ExitCode -ne 0) {throw "Launcher bundle verification failed: $($check.ExitCode)"}
    Copy-Item -LiteralPath $exe -Destination (Join-Path $stage 'Network-Reachability-Toolkit.exe')
    $archive=Join-Path $Destination "Network-Reachability-Toolkit-$version-windows.zip"
    if (Test-Path -LiteralPath $archive) {throw "Archive already exists: $archive"}
    [IO.Compression.ZipFile]::CreateFromDirectory($stage,$archive,[IO.Compression.CompressionLevel]::Optimal,$false)
    Get-Item -LiteralPath $exe,$archive | Select-Object Name,Length
} finally {
    if (Test-Path -LiteralPath $work) {Remove-Item -LiteralPath $work -Recurse -Force}
}
