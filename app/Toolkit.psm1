# SPDX-License-Identifier: MIT
# Network Reachability Toolkit | Mustafa Hasan (@Mustafaiq1998x)
$script:Root = Split-Path -Parent $PSScriptRoot
$script:Version = '0.3.0'
$script:IssueUrl = 'https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/issues/new?template=connectivity-report.md'
$script:Resolvers = @(
    @{Name='Cloudflare'; Address='1.1.1.1'; Https='https://cloudflare-dns.com/dns-query'},
    @{Name='Google'; Address='8.8.8.8'; Https='https://dns.google/dns-query'},
    @{Name='Quad9'; Address='9.9.9.9'; Https='https://dns.quad9.net/dns-query'},
    @{Name='OpenDNS'; Address='208.67.222.222'; Https='https://doh.opendns.com/dns-query'},
    @{Name='AdGuard'; Address='94.140.14.14'; Https='https://dns.adguard-dns.com/dns-query'}
)

function Get-NrtPreset {
    param([ValidateSet('baseline','rockstar','gaming','social-media','messaging','news','streaming')][string]$Name='baseline')
    $p = Get-Content -LiteralPath (Join-Path $script:Root "presets/$Name.json") -Raw -Encoding UTF8 | ConvertFrom-Json
    return $p
}
function ConvertTo-NrtTargets {
    param([string[]]$Names)
    $result = @($Names | ForEach-Object { $_ -split '[,\s;]+' } | Where-Object { $_ } | ForEach-Object {
        $n = $_.Trim().TrimEnd('.').ToLowerInvariant()
        if ($n.Length -gt 253 -or $n -notmatch '^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$') { throw "Invalid hostname: $n. Supply hostnames without URL paths or ports." }
        $n
    } | Select-Object -Unique)
    if ($result.Count -gt 12) { throw 'At most 12 hostnames per diagnostic run.' }
    return $result
}
function ConvertTo-NrtIPs {
    param([string[]]$Addresses)
    $result = @($Addresses | ForEach-Object { $_ -split '[,\s;]+' } | Where-Object { $_ } | ForEach-Object {
        $p = $null
        if ($_ -notmatch '^(?:[0-9]{1,3}\.){3}[0-9]{1,3}$' -or -not [Net.IPAddress]::TryParse($_,[ref]$p) -or $p.AddressFamily -ne 'InterNetwork' -or $p.ToString() -ne $_) { throw "Invalid individual IPv4 address: $_" }
        $p.ToString()
    } | Select-Object -Unique)
    if ($result.Count -gt 8) { throw 'At most 8 individual IPv4 addresses per run.' }
    return $result
}
function Get-NrtA {
    param([string]$Name,[string]$Server,[switch]$TcpOnly)
    try {
        $p=@{Name=$Name;Type='A';DnsOnly=$true;NoHostsFile=$true;QuickTimeout=$true;ErrorAction='Stop'}
        if ($Server) { $p.Server=$Server }
        if ($TcpOnly) { $p.TcpOnly=$true }
        $a=@(Resolve-DnsName @p | Where-Object { $_.Type -eq 'A' -and $_.IPAddress } | Select-Object -ExpandProperty IPAddress -Unique)
        $status=if ($a.Count) {'PASS'} else {'NO_A'}
        return [pscustomobject]@{Status=$status;Addresses=$a}
    } catch { return [pscustomobject]@{Status='FAIL';Addresses=@()} }
}
function Test-NrtTcp {
    param([string]$Address,[int]$Seconds=5)
    $client = New-Object Net.Sockets.TcpClient
    $pending = $null
    try {
        $pending=$client.BeginConnect([Net.IPAddress]::Parse($Address),443,$null,$null)
        if (-not $pending.AsyncWaitHandle.WaitOne($Seconds*1000)) { return 'TIMEOUT' }
        $client.EndConnect($pending)
        return 'PASS'
    } catch { return 'FAIL' }
    finally { $client.Close(); if ($pending) { $pending.AsyncWaitHandle.Close() } }
}
function Get-NrtHttps {
    param([string]$Url,[int]$ConnectTimeout=5,[int]$Timeout=12,[switch]$HeadOnly)
    $format='%{remote_ip}|%{http_code}|%{time_namelookup}|%{time_connect}|%{time_appconnect}|%{time_starttransfer}|%{time_total}'
    $argsList=@('--disable','--ipv4','--silent','--output','NUL','--connect-timeout',"$ConnectTimeout",'--max-time',"$Timeout",'--write-out',$format)
    if ($HeadOnly) { $argsList += '--head' }
    $raw=& curl.exe @argsList $Url 2>$null
    $ec=$LASTEXITCODE
    $f=([string]($raw -join '')) -split '\|'
    if ($f.Count -ne 7) { return [pscustomobject]@{Peer='';TCP='UNKNOWN';TLS='UNKNOWN';HTTP='000';Exit=$ec;Seconds='';DnsSeconds='';TcpSeconds='';TlsSeconds='';FirstByteSeconds=''} }
    $tcp=if ($f[3] -match '[1-9]') {'PASS'} else {'FAIL'}
    $tls=if ($tcp -ne 'PASS') {'N/A'} elseif ($f[4] -match '[1-9]') {'PASS'} else {'FAIL'}
    return [pscustomobject]@{Peer=$f[0];TCP=$tcp;TLS=$tls;HTTP=$f[1];Exit=$ec;Seconds=$f[6];DnsSeconds=$f[2];TcpSeconds=$f[3];TlsSeconds=$f[4];FirstByteSeconds=$f[5]}
}
function Test-NrtUdpDns {
    param([string]$Address)
    # One ordinary A query for example.com. UDP only; no fallback or retries.
    [byte[]]$query=@(0,0,1,0,0,1,0,0,0,0,0,0,7,101,120,97,109,112,108,101,3,99,111,109,0,0,1,0,1)
    $id=Get-Random -Minimum 0 -Maximum 65536
    $query[0]=[byte]($id -shr 8); $query[1]=[byte]($id -band 255)
    $udp=New-Object Net.Sockets.UdpClient
    try {
        $udp.Client.ReceiveTimeout=3000
        $udp.Connect([Net.IPAddress]::Parse($Address),53)
        [void]$udp.Send($query,$query.Length)
        $peer=New-Object Net.IPEndPoint ([Net.IPAddress]::Any),0
        [byte[]]$reply=$udp.Receive([ref]$peer)
        if ($reply.Length -lt 12 -or $reply[0] -ne $query[0] -or $reply[1] -ne $query[1] -or -not ($reply[2] -band 128)) { return 'INVALID_REPLY' }
        if ($reply[2] -band 2) { return 'TRUNCATED' }
        $rcode=$reply[3] -band 15
        if ($rcode -ne 0) { return "RCODE_$rcode" }
        $answers=([int]$reply[6]*256)+[int]$reply[7]
        if ($answers -gt 0) { return 'PASS' }
        return 'NO_ANSWER'
    } catch { return 'NO_REPLY' }
    finally { $udp.Close() }
}
function Get-NrtResolverResults {
    param([switch]$TestDoh,[int]$ConnectTimeout=5,[int]$Timeout=12)
    foreach ($r in $script:Resolvers) {
        $udp=Test-NrtUdpDns -Address $r.Address
        $tcp=Get-NrtA -Name 'example.com' -Server $r.Address -TcpOnly
        $https='NOT_TESTED'
        if ($TestDoh) {
            $h=Get-NrtHttps -Url $r.Https -ConnectTimeout $ConnectTimeout -Timeout $Timeout -HeadOnly
            $https=if ($h.HTTP -ne '000') { 'HTTP_'+$h.HTTP } else { 'NO_HTTP' }
        }
        [pscustomobject]@{Resolver=$r.Name;Address=$r.Address;UDP53=$udp;TCP53=$tcp.Status;DoHEndpoint=$https}
    }
}
function Get-NrtNetworkInfo {
    param([switch]$IncludeLocalNetwork,[string]$ManualPublicIP)
    $info=[ordered]@{Windows=[Environment]::OSVersion.VersionString;PowerShell=$PSVersionTable.PSVersion.ToString();TimeZone=[TimeZoneInfo]::Local.Id;PrivateDetailsIncluded=[bool]$IncludeLocalNetwork;Interfaces=@();ManualPublicIP=''}
    if ($IncludeLocalNetwork) {
        try {
            $info.Interfaces=@(Get-NetIPConfiguration -ErrorAction Stop | ForEach-Object {
                [pscustomobject]@{Interface=$_.InterfaceAlias;IPv4=@($_.IPv4Address.IPAddress | Where-Object {$_});Gateway=@($_.IPv4DefaultGateway.NextHop | Where-Object {$_});DNS=@($_.DNSServer.ServerAddresses | Where-Object {$_})}
            })
        } catch { $info.Interfaces=@(); $info.Note='Local interface details unavailable.' }
        if ($ManualPublicIP) {
            $parsed=$null
            if (-not [Net.IPAddress]::TryParse($ManualPublicIP,[ref]$parsed)) { throw 'Invalid manually supplied public IP.' }
            $info.ManualPublicIP=$parsed.ToString()
        }
    }
    return [pscustomobject]$info
}
function Get-NrtStage {
    param($Dns,$Https)
    if ($Https.HTTP -match '^[1-5][0-9][0-9]$') { return 'HTTP_RESPONSE' }
    if ($Https.TCP -eq 'PASS') {
        if ($Https.TLS -eq 'PASS') { return 'HTTP_NO_RESPONSE' }
        return 'TLS_NOT_ESTABLISHED'
    }
    if ($Dns.Status -ne 'PASS') { return 'DNS_OR_CONNECTION_FAILURE' }
    if ($Https.TCP -eq 'FAIL') { return 'TCP_NOT_ESTABLISHED' }
    return 'UNKNOWN'
}
function Invoke-NrtDiagnostic {
    [CmdletBinding()]
    param(
        [string[]]$TargetHost=@(),
        [string[]]$DirectIPv4=@(),
        [switch]$CheckResolvedIPs,
        [switch]$TestPublicDns,
        [switch]$TestDoh,
        [switch]$IncludeLocalNetwork,
        [string]$ManualPublicIP='',
        [string]$Country='',
        [string]$ISP='',
        [string]$ASN='',
        [string]$Label='Local connection',
        [ValidateRange(1,20)][int]$ConnectTimeout=5,
        [ValidateRange(2,30)][int]$Timeout=12
    )
    if ($env:OS -ne 'Windows_NT') { throw 'This diagnostic runs on Windows.' }
    if ($Timeout -lt $ConnectTimeout) { throw 'Total timeout must be at least the connection timeout.' }
    $names=@(ConvertTo-NrtTargets $TargetHost); $ips=@(ConvertTo-NrtIPs $DirectIPv4)
    if ($Country) { $Country=$Country.Trim().ToUpperInvariant(); if ($Country -notmatch '^[A-Z]{2}$') { throw 'Country must be a two-letter code, e.g. IQ.' } }
    $ISP=$ISP.Trim(); if ($ISP -and ($ISP.Length -gt 80 -or $ISP -notmatch '^[\p{L}\p{N} .(),&-]+$')) { throw 'ISP must be a short plain-text provider name.' }
    if ($ASN) { $ASN=$ASN.Trim().ToUpperInvariant(); if ($ASN -notmatch '^(AS)?[0-9]{1,10}$') { throw 'ASN must be a number or AS number.' }; if ($ASN -notmatch '^AS') { $ASN='AS'+$ASN } }
    if ($Label.Length -gt 80 -or $Label -match '[\r\n\x00-\x1f]') { throw 'Use a short single-line report label.' }
    if ($TestDoh) { $TestPublicDns=$true }
    if (-not ($names.Count -or $ips.Count -or $TestPublicDns)) { throw 'Select at least one test.' }
    if (($names.Count -or $TestPublicDns) -and -not (Get-Command Resolve-DnsName -ErrorAction SilentlyContinue)) { throw 'Resolve-DnsName is required.' }
    if (($names.Count -or $TestDoh) -and -not (Get-Command curl.exe -ErrorAction SilentlyContinue)) { throw 'curl.exe is required.' }
    $started=(Get-Date).ToUniversalTime().ToString('o')
    $network=Get-NrtNetworkInfo -IncludeLocalNetwork:$IncludeLocalNetwork -ManualPublicIP $ManualPublicIP
    $rows=@(foreach ($n in $names) {
        $dns=Get-NrtA -Name $n
        $h=Get-NrtHttps -Url "https://$n/" -ConnectTimeout $ConnectTimeout -Timeout $Timeout
        $direct='NOT_TESTED'
        if ($CheckResolvedIPs -and $dns.Addresses.Count) { $direct=Test-NrtTcp -Address $dns.Addresses[0] -Seconds $ConnectTimeout }
        [pscustomobject]@{Host=$n;DNS=$dns.Status;IPv4=@($dns.Addresses);PeerIP=$h.Peer;TCP=$h.TCP;TLS=$h.TLS;HTTP=$h.HTTP;CurlExit=$h.Exit;Seconds=$h.Seconds;DNSSeconds=$h.DnsSeconds;TCPSeconds=$h.TcpSeconds;TLSSeconds=$h.TlsSeconds;FirstByteSeconds=$h.FirstByteSeconds;DirectTCP=$direct;Stage=(Get-NrtStage $dns $h)}
    })
    $explicit=@(foreach ($ip in $ips) { [pscustomobject]@{Address=$ip;Port=443;TCP=(Test-NrtTcp -Address $ip -Seconds $ConnectTimeout)} })
    $resolvers=@(); if ($TestPublicDns) { $resolvers=@(Get-NrtResolverResults -TestDoh:$TestDoh -ConnectTimeout $ConnectTimeout -Timeout $Timeout) }
    return [pscustomobject]@{Schema='nrt-local-v2';Version=$script:Version;StartedUTC=$started;FinishedUTC=(Get-Date).ToUniversalTime().ToString('o');Label=$Label;Country=$Country;ISP=$ISP;ASN=$ASN;Timeouts=[pscustomobject]@{Connect=$ConnectTimeout;Total=$Timeout};Network=$network;Targets=$rows;DirectIPv4=$explicit;PublicDNS=$resolvers}
}
function ConvertTo-NrtText {
    param($Report)
    $lines=@('NETWORK REACHABILITY TOOLKIT | '+$Report.Version,'Founder: Mustafa Hasan (@Mustafaiq1998x)',"UTC: $($Report.StartedUTC)","Network label: $($Report.Label)","Country / ISP / ASN: $($Report.Country) / $($Report.ISP) / $($Report.ASN)",('-'*84))
    $lines+= 'HOST CONNECTIVITY (IPv4, HTTPS/443)'
    $lines+= (($Report.Targets | Format-Table Host,DNS,TCP,TLS,HTTP,DirectTCP,Stage -AutoSize | Out-String -Width 180).TrimEnd())
    if (@($Report.DirectIPv4).Count) { $lines+='EXPLICIT DIRECT IPv4 (443)'; $lines+=(($Report.DirectIPv4 | Format-Table -AutoSize | Out-String -Width 140).TrimEnd()) }
    if (@($Report.PublicDNS).Count) { $lines+='PUBLIC DNS: example.com A; UDP-only and TCP-only'; $lines+=(($Report.PublicDNS | Format-Table -AutoSize | Out-String -Width 140).TrimEnd()) }
    $lines+= 'NETWORK INFORMATION (PRIVATE LOCAL COPY)'
    $lines+= ($Report.Network | ConvertTo-Json -Depth 6)
    $lines+= 'HTTP response, including 403/404/451, is not proof of working login. Timeouts are not proof of censorship. Proxy/CDN paths may differ. DNS checks cannot establish whether a resolver is deliberately blocked.'
    return ($lines -join [Environment]::NewLine)
}
function New-NrtPublicReport {
    param($Report)
    # Explicit whitelist. No raw network information, source IP, peer IP, labels, or explicit direct-IP targets.
    $hosts=@(foreach ($t in $Report.Targets) {
        $name=[string]$t.Host
        if ($name -match '\.(local|internal|lan|home|test|invalid|example|localhost|arpa)$' -or $name -match '^(localhost|[0-9.]+)$') { continue }
        [pscustomobject]@{host=$name;dns=$t.DNS;tcp=$t.TCP;tls=$t.TLS;http=$t.HTTP;direct_tcp=$t.DirectTCP;stage=$t.Stage;curl_exit=$t.CurlExit}
    })
    $dns=@(foreach ($r in $Report.PublicDNS) { [pscustomobject]@{resolver=$r.Resolver;udp53=$r.UDP53;tcp53=$r.TCP53;doh_endpoint=$r.DoHEndpoint} })
    return [pscustomobject]@{schema='nrt-public-v1';tool_version=$Report.Version;date_utc=([datetime]$Report.StartedUTC).ToUniversalTime().ToString('yyyy-MM-dd');country=$Report.Country;isp=$Report.ISP;asn=$Report.ASN;source='NRT self-reported';targets=$hosts;public_dns=$dns}
}
function ConvertTo-NrtPublicMarkdown {
    param($PublicReport)
    $json=$PublicReport | ConvertTo-Json -Depth 8
    $fence=([string][char]96)*3
    return (@('## Connectivity observation (not a confirmed block)', 'I reviewed this report for personal information and chose to share it publicly. This is a self-reported measurement, not an attribution of censorship.','',($fence+'json'),$json,$fence,'','Optional context: add a sanitized error description or public OONI measurement URL.') -join [Environment]::NewLine)
}
function Export-NrtReports {
    [CmdletBinding()]
    param([Parameter(Mandatory=$true)]$Report,[string]$Destination=(Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'NRT-Reports'))
    $folder=Join-Path $Destination ('NRT-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N').Substring(0,8))
    [void](New-Item -ItemType Directory -Path $folder -Force)
    $txt=ConvertTo-NrtText $Report
    $json=$Report | ConvertTo-Json -Depth 10
    $public=New-NrtPublicReport $Report
    $publicMd=ConvertTo-NrtPublicMarkdown $public
    $json | Set-Content -LiteralPath (Join-Path $folder 'report.private.json') -Encoding UTF8
    $txt | Set-Content -LiteralPath (Join-Path $folder 'report.private.txt') -Encoding UTF8
    $fence=([string][char]96)*3
    @('# Private connectivity report','Review before sharing.',$fence,$txt,$fence) | Set-Content -LiteralPath (Join-Path $folder 'report.private.md') -Encoding UTF8
    $encoded=[Net.WebUtility]::HtmlEncode($txt)
    ('<!doctype html><html lang="en"><meta charset="utf-8"><title>Private NRT report</title><style>body{font:16px system-ui;margin:2rem;color:#142339}pre{white-space:pre-wrap;padding:1rem;background:#edf3f7}</style><h1>Private connectivity report</h1><p>Review before sharing.</p><pre>'+$encoded+'</pre></html>') | Set-Content -LiteralPath (Join-Path $folder 'report.private.html') -Encoding UTF8
    $public | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $folder 'report.public.json') -Encoding UTF8
    $publicMd | Set-Content -LiteralPath (Join-Path $folder 'report.public.md') -Encoding UTF8
    return $folder
}
function Open-NrtSubmission {
    param([Parameter(Mandatory=$true)][string]$ReviewedMarkdown)
    # User has already reviewed and explicitly agreed. Nothing is posted automatically.
    if (-not (Get-Command Set-Clipboard -ErrorAction SilentlyContinue)) { throw 'Clipboard unavailable. Save the public Markdown and paste it into a GitHub issue manually.' }
    Set-Clipboard -Value $ReviewedMarkdown
    Start-Process $script:IssueUrl
}
Export-ModuleMember -Function Get-NrtPreset,ConvertTo-NrtTargets,ConvertTo-NrtIPs,Invoke-NrtDiagnostic,ConvertTo-NrtText,New-NrtPublicReport,ConvertTo-NrtPublicMarkdown,Export-NrtReports,Open-NrtSubmission
