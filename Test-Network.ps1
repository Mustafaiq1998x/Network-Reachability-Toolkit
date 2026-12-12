# SPDX-License-Identifier: MIT
# Project by Mustafa Hasan (@Mustafaiq1998x)
[CmdletBinding()]
param(
    [ValidateSet('Full','DNS','TCP','TLS','HTTPS','DirectIP')]
    [string]$Mode = 'Full',
    [string[]]$TargetHost = @('example.com'),
    [string[]]$DirectIPv4 = @(),
    [ValidateRange(1,30)][int]$ConnectTimeout = 5,
    [ValidateRange(2,60)][int]$Timeout = 15,
    [string]$Label = 'Local connection',
    [string]$OutputPath
)

# A bounded, interactive diagnostic: HTTPS/443 only; no port scans, credentials,
# proxy/VPN configuration changes, background jobs or uploads.
if ($Timeout -lt $ConnectTimeout) { throw 'Timeout must be >= ConnectTimeout.' }
if ($TargetHost.Count -gt 12 -or $DirectIPv4.Count -gt 8) { throw 'Use at most 12 hostnames and 8 explicit IPv4 addresses per run.' }
if ($Label -match '[\r\n\x00-\x1f]') { throw 'Label must be a single line.' }
$TargetHost = @($TargetHost | ForEach-Object {
    $name = $_.Trim().TrimEnd('.').ToLowerInvariant()
    if ($name.Length -gt 253 -or $name -notmatch '^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$') {
        throw "Supply a DNS hostname only, without URL, path, wildcard or port: $_"
    }
    $name
} | Select-Object -Unique)
$DirectIPv4 = @($DirectIPv4 | ForEach-Object {
    $address = $null
    if ($_ -notmatch '^(?:[0-9]{1,3}\.){3}[0-9]{1,3}$' -or -not [System.Net.IPAddress]::TryParse($_, [ref]$address) -or $address.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork -or $address.ToString() -ne $_) {
        throw "Supply an individual canonical IPv4 address: $_"
    }
    $address.ToString()
} | Select-Object -Unique)
if ($Mode -eq 'DirectIP' -and $DirectIPv4.Count -eq 0) { throw 'DirectIP mode requires -DirectIPv4.' }
if ($Mode -ne 'DirectIP' -and $TargetHost.Count -eq 0) { throw 'Supply at least one hostname.' }
if ($Mode -ne 'DirectIP' -and -not (Get-Command Resolve-DnsName -ErrorAction SilentlyContinue)) { throw 'Resolve-DnsName is required. Run on Windows.' }
if ($Mode -in @('Full','TLS','HTTPS') -and -not (Get-Command curl.exe -ErrorAction SilentlyContinue)) { throw 'curl.exe is required (included with modern Windows 10/11).' }

function Get-IPv4Answer([string]$Name) {
    try {
        $records = @(Resolve-DnsName -Name $Name -Type A -DnsOnly -QuickTimeout -ErrorAction Stop | Where-Object { $_.Type -eq 'A' -and $_.IPAddress } | Select-Object -ExpandProperty IPAddress -Unique)
        if ($records.Count) { return [pscustomobject]@{ Status = 'PASS'; Addresses = $records } }
        return [pscustomobject]@{ Status = 'NO_A'; Addresses = @() }
    } catch { return [pscustomobject]@{ Status = 'FAIL'; Addresses = @() } }
}

function Test-DirectTcp([string]$Address, [int]$Seconds) {
    $client = New-Object System.Net.Sockets.TcpClient
    $pending = $null
    try {
        $pending = $client.BeginConnect([System.Net.IPAddress]::Parse($Address), 443, $null, $null)
        if (-not $pending.AsyncWaitHandle.WaitOne($Seconds * 1000)) { return 'TIMEOUT' }
        $client.EndConnect($pending)
        return 'PASS'
    } catch { return 'FAIL' }
    finally {
        $client.Close()
        if ($null -ne $pending) { $pending.AsyncWaitHandle.Close() }
    }
}

function Get-HttpsResult([string]$Name) {
    # Do not follow redirects, send credentials or save response bodies.
    # --disable, first, prevents per-user curl configuration from changing the test.
    $format = '%{remote_ip}|%{http_code}|%{time_namelookup}|%{time_connect}|%{time_appconnect}|%{time_starttransfer}|%{time_total}'
    $raw = & curl.exe --disable --ipv4 --silent --output NUL --connect-timeout $ConnectTimeout --max-time $Timeout --write-out $format "https://$Name/" 2>$null
    $exitCode = $LASTEXITCODE
    $fields = ([string]($raw -join '')) -split '\|'
    if ($fields.Count -ne 7) {
        return [pscustomobject]@{ Peer='-'; TCP='UNKNOWN'; TLS='UNKNOWN'; HTTP='---'; Exit=$exitCode; Seconds='-' }
    }
    $tcp = if ($fields[3] -match '[1-9]') { 'PASS' } else { 'FAIL' }
    $tls = if ($tcp -ne 'PASS') { 'N/A' } elseif ($fields[4] -match '[1-9]') { 'PASS' } else { 'FAIL' }
    return [pscustomobject]@{ Peer=$fields[0]; TCP=$tcp; TLS=$tls; HTTP=$fields[1]; Exit=$exitCode; Seconds=$fields[6] }
}

$started = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz')
$rows = @()
$direct = @()
if ($Mode -ne 'DirectIP') {
    foreach ($name in $TargetHost) {
        Write-Host "Checking $name ..." -ForegroundColor DarkCyan
        $dns = Get-IPv4Answer $name
        $first = if ($dns.Addresses.Count) { $dns.Addresses[0] } else { '-' }
        $peer = '-'; $tcp = '-'; $tls = '-'; $http = '-'; $exitCode = '-'; $seconds = '-'
        if ($Mode -eq 'TCP') {
            if ($dns.Status -eq 'PASS') { $tcp = Test-DirectTcp $first $ConnectTimeout; $peer = $first }
            else { $tcp = 'N/A' }
        } elseif ($Mode -in @('Full','TLS','HTTPS')) {
            $h = Get-HttpsResult $name
            $peer = $h.Peer; $tcp = $h.TCP; $tls = $h.TLS; $http = $h.HTTP; $exitCode = $h.Exit; $seconds = $h.Seconds
        }
        $rows += [pscustomobject]@{ Hostname=$name; DNS=$dns.Status; First_A=$first; Peer_IP=$peer; TCP=$tcp; TLS=$tls; HTTP=$http; Exit=$exitCode; Seconds=$seconds }
    }
}
if ($Mode -in @('Full','DirectIP')) {
    foreach ($ip in $DirectIPv4) {
        Write-Host "Checking $ip`:443 ..." -ForegroundColor DarkCyan
        $direct += [pscustomobject]@{ IPv4=$ip; Port=443; TCP=(Test-DirectTcp $ip $ConnectTimeout) }
    }
}
$lines = @(
    '====================================================================',
    'NETWORK REACHABILITY TOOLKIT | v0.1.0',
    'Author: Mustafa Hasan (@Mustafaiq1998x)',
    "Started: $started | Mode: $Mode | Label: $Label",
    'IPv4 / HTTPS 443 | Diagnostic results, not proof of censorship',
    '===================================================================='
)
if ($rows.Count) {
    $cols = switch ($Mode) {
        'DNS' { @('Hostname','DNS','First_A') }
        'TCP' { @('Hostname','DNS','First_A','TCP') }
        default { @('Hostname','DNS','First_A','Peer_IP','TCP','TLS','HTTP','Exit','Seconds') }
    }
    $lines += (($rows | Format-Table -Property $cols -AutoSize | Out-String -Width 320).TrimEnd() -split '\r?\n')
}
if ($direct.Count) {
    $lines += 'DIRECT IPv4 TEST (TCP 443 only; no DNS/TLS/HTTP)'
    $lines += (($direct | Format-Table -AutoSize | Out-String -Width 160).TrimEnd() -split '\r?\n')
}
$lines += @('', 'PASS = completed stage; FAIL/TIMEOUT = stage did not complete', 'HTTP 000 = no HTTP status; curl exit 28 = timeout', 'HTTP 3xx/4xx/5xx still means an HTTP response was received.', 'DNS and curl resolve independently; peer may be a configured proxy.', 'Reachability failures alone cannot establish blocking, scope or actor.', '====================================================================')
foreach ($line in $lines) {
    $color = if ($line -match '\b(FAIL|TIMEOUT|000|UNKNOWN|NO_A)\b' -and $line -notmatch ' = ') { 'Yellow' } else { 'White' }
    Write-Host $line -ForegroundColor $color
}
if ($OutputPath) {
    $lines | Set-Content -LiteralPath $OutputPath -Encoding UTF8
    Write-Host "Report saved: $OutputPath"
}
