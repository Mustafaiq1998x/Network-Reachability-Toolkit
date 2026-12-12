# One-line PowerShell diagnostics

No script download or execution-policy change is required. Paste the following line into PowerShell on Windows. It uses standard DNS resolution and ordinary HTTPS requests, does not follow redirects, and prints results only after the requests finish. It makes no system configuration changes.

Replace the explicit hostnames with a small set of services you want to diagnose. The line below is the Rockstar case-study example, not a country-specific tool. It records the first DNS A record and actual curl peer separately; these need not match.

```powershell
& { $ProgressPreference='SilentlyContinue'; $started=Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'; $rows=foreach($d in @('www.rockstargames.com','socialclub.rockstargames.com','rgl-prod.ros.rockstargames.com','support.rockstargames.com','gamedownloads.rockstargames.com','www.playstation.com','www.xbox.com','www.google.com')){$ips=@(Resolve-DnsName -Name $d -Type A -DnsOnly -QuickTimeout -ErrorAction SilentlyContinue | Where-Object {$_.Type -eq 'A' -and $_.IPAddress} | Select-Object -ExpandProperty IPAddress); $v=((& curl.exe --disable -4 -s -o NUL --connect-timeout 5 --max-time 15 -w '%{remote_ip}|%{http_code}|%{time_connect}|%{time_appconnect}' "https://$d/" 2>$null) -join '') -split '\|'; $ec=$LASTEXITCODE; $tcp=if($v[2] -match '[1-9]'){'PASS'}else{'FAIL'}; $tls=if($tcp -eq 'FAIL'){'N/A'}elseif($v[3] -match '[1-9]'){'PASS'}else{'FAIL'}; [pscustomobject]@{Host=$d;DNS=if($ips.Count){'PASS'}else{'FAIL'};First_A=$ips[0];Peer_IP=$v[0];TCP=$tcp;TLS=$tls;HTTP=$v[1];Exit=$ec}}; Write-Host "NETWORK REACHABILITY | $started" -ForegroundColor Cyan; $rows | Format-Table -AutoSize; Write-Host 'HTTP 000 = no status; Exit 28 = timeout. Failure is not proof of blocking.' }
```

For the full set of checks, including explicit direct-IP testing and optional report files, use `Full-Test.ps1` from the repository. See the [README](../README.md) for usage and limitations.
