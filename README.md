# Network Reachability Toolkit

[العربية](README.ar.md) | [Case study: Rockstar Games in Iraq](docs/iraq-case-study.md)

A small, open-source PowerShell toolkit for reproducible network reachability diagnostics on Windows. Test a website or an online service from your own connection and distinguish DNS, TCP, TLS and HTTP failures without changing network settings.

**Created by Mustafa Hasan ([@Mustafaiq1998x](https://github.com/Mustafaiq1998x)).** The project grew out of his December 2026 investigation into suspected restrictions on Rockstar Games services in Iraq. The toolkit is designed for users in any country, not just Iraq.

> A failed connection is an observation, not proof of censorship. The toolkit does not identify who caused a failure or establish a nationwide block.

## Requirements

- Windows 10 or 11, Windows PowerShell 5.1 or PowerShell 7 on Windows.
- `Resolve-DnsName` and `curl.exe` for the relevant tests; no third-party PowerShell modules or administrator privileges required.
- A normal internet connection. Use only a few relevant hostnames for ordinary diagnostics.

## Quick start

Download the repository, extract it, and open PowerShell in its directory. Review the scripts before executing them. Use the existing PowerShell execution policy; if script execution is restricted, the [copy-paste example](examples/CopyPaste.md) can be entered directly without changing that policy.

```powershell
.\Full-Test.ps1 -TargetHost 'example.com','www.google.com'
```

Replace these hostnames with the websites or services you want to test. Pass hostnames only, not URL paths or ports. Tests use IPv4 and HTTPS (TCP port 443). No IP ranges, port ranges or background scans are supported.

Save a report to a file (an existing file at this path will be replaced):

```powershell
.\Full-Test.ps1 -TargetHost 'example.com','www.google.com' -Label 'Home connection' -OutputPath '.\reachability-report.txt'
```

Rockstar Games example, using a preselected list of relevant services:

```powershell
.\examples\Rockstar-Test.ps1 -Label 'Home connection' -OutputPath '.\rockstar-report.txt'
```

The case-study script optionally accepts `-DirectIPv4` if you want to test specific destination addresses that you have independently confirmed. Destination IPs can change over time, especially on CDNs.

## Available scripts

| Script | Purpose |
| --- | --- |
| `Full-Test.ps1` | DNS and staged HTTPS connectivity; optional explicit direct-IP checks |
| `DNS-Test.ps1` | IPv4 address resolution via the system's DNS configuration |
| `TCP-Test.ps1` | TCP 443 connection to the first returned IPv4 address |
| `TLS-Test.ps1` | TLS completion inferred from an ordinary HTTPS request, with TCP and HTTP context |
| `HTTPS-Test.ps1` | HTTP response status and curl exit code, with connection-stage context |
| `Direct-IP-Test.ps1` | TCP 443 to explicitly supplied individual IPv4 addresses, without DNS |
| `Test-Network.ps1` | Shared implementation; also usable directly with `-Mode` |

All wrappers share the same engine, so changes to the diagnostic logic remain consistent.

```powershell
.\DNS-Test.ps1 -TargetHost 'example.com'
.\TCP-Test.ps1 -TargetHost 'example.com'
.\TLS-Test.ps1 -TargetHost 'example.com'
.\HTTPS-Test.ps1 -TargetHost 'example.com'
.\Test-Network.ps1 -Mode Full -TargetHost 'example.com'
```

For direct-IP testing, obtain the current IPv4 address using the DNS test, then supply that address to `-DirectIPv4`. This checks only whether TCP 443 connects, not HTTPS identity or content. Do not treat a historical address as the current service address.

## Interpret results

| Field | Meaning |
| --- | --- |
| `DNS` | System DNS A-record query result |
| `First_A` | First IPv4 address returned by the separate DNS check |
| `Peer_IP` | Actual curl peer address, which may be a configured proxy |
| `TCP` | Connection completed, failed, timed out or was not applicable |
| `TLS` | TLS handshake completion inferred from curl timing, not a certificate audit |
| `HTTP` | HTTP response status; `000` means no HTTP status was received |
| `Exit` | Native curl exit code; `28` means timeout |
| `Seconds` | Total curl time, in seconds |

A `301`, `403`, `404` or `503` is still an HTTP response. DNS and curl can resolve independently and CDN responses can differ. A completed TLS handshake does not prove a game login or multiplayer session will work. See [interpretation guide](docs/interpretation.md) for limitations.

## Reproducible reporting

Record the timestamp and network/ISP name (and ASN if known). Repeat the same small test from independent, authorized connections at approximately the same time. Keep reference sites and timeouts consistent. Compare failure stages, not just the word `FAIL`.

The toolkit does not query your public IP, request credentials, collect response bodies, modify DNS/VPN settings, or automatically upload results. A report contains destination names and IP addresses plus the label you supply. Remote servers will naturally see the source connection. Review results before sharing: remove internal hostnames, personal labels, account information and any other sensitive data.

## Contributions and license

See [CONTRIBUTING.md](CONTRIBUTING.md). Licensed under [MIT](LICENSE). The toolkit is independent and is not affiliated with Rockstar Games, Take-Two, OONI or RIPE NCC.

**Release status:** v0.1.0 initial source release. The implementation was reviewed statically; execution on Windows still needs validation. Please report reproducible bugs with Windows/PowerShell versions and sanitized output.
