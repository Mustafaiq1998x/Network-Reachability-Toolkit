<p align="center"><img src="assets/banner.svg" alt="Network Reachability Toolkit: measure, compare, document" width="100%"></p>

# Network Reachability Toolkit

[![Version](https://img.shields.io/badge/version-0.3.0-0d7490)](CHANGELOG.md)
[![Platforms](https://img.shields.io/badge/platforms-Windows%20%7C%20Linux%20%7C%20Termux-2563eb)](#quick-start)
[![License](https://img.shields.io/badge/license-MIT-16805c)](LICENSE)

[العربية](README.ar.md) · [Download ZIP](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/archive/refs/heads/main.zip) · [Submit an observation](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/issues/new?template=connectivity-report.md) · [Iraq case study](docs/iraq-case-study.md) · [Roadmap](ROADMAP.md)

**A worldwide, open-source cross-platform toolkit for measuring ordinary website and service reachability and documenting possible internet restrictions.** Founded by **Mustafa Hasan ([@Mustafaiq1998x](https://github.com/Mustafaiq1998x))** after his December 2026 investigation into suspected restrictions on Rockstar Games services in Iraq. The toolkit is not limited to Iraq or Rockstar.

> Failed connections are observations, not proof of censorship. The project does not identify a responsible actor, establish a nationwide block, or test multiplayer sessions or account authentication.

## Download and project website

[**Releases and downloads**](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/releases) · [Tags](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/tags) · [Project website and dashboard](https://mustafaiq1998x.github.io/Network-Reachability-Toolkit/) · [Platform guide](docs/platforms.md)

| Platform | Option |
| --- | --- |
| Windows | Unsigned native EXE launcher with bundled PowerShell source, portable ZIP, or original PowerShell scripts |
| Linux | Python 3 standard-library CLI, no pip dependencies |
| Android | Termux + Python 3 CLI (no APK in this release) |

Release v0.3.0 is a cross-platform **preview**. Download published assets from Releases, verify SHA-256 checksums, and review source. Android physical-device and visual Windows GUI tests remain pending. If GitHub Pages has not been enabled yet, the project site source is in `docs/`.

## Quick start (Windows)

Download the EXE or portable ZIP from [Releases](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/releases). The EXE contains the PowerShell source: choose a folder to extract it, then choose GUI or CLI. It does not change script policy or install a background service. The standalone EXE is an unsigned launcher, not a fully native diagnostic engine. The original source-only steps below remain supported.

1. Download and extract the [repository ZIP](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/archive/refs/heads/main.zip).
2. Review the source. Double-click `Launch-Toolkit.cmd` to open the graphical launcher, or open PowerShell in the extracted folder.
3. Start the interactive launcher:

```powershell
.\Launch-Toolkit.ps1
```

Choose GUI or CLI. You can also launch directly:

```powershell
.\Launch-Toolkit.ps1 -Mode GUI
.\Launch-Toolkit.ps1 -Mode CLI
```

Windows 10/11 with Windows PowerShell 5.1 or PowerShell 7 on Windows, `Resolve-DnsName` and `curl.exe` are required for the relevant tests. The GUI uses Windows Forms and requires STA. The double-click launcher uses Windows PowerShell with STA. No administrator access, module downloads, or changes to execution policy are required by the toolkit. Follow your device's existing script policy; the [copy-paste example](examples/CopyPaste.md) remains available.

## Linux and Android (Termux)

Download the Linux/Termux source archive from [Releases](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/releases), extract it, then run:

```bash
python3 portable/nrt.py
```

On Android, use the maintained Termux app and install Python with `pkg install python`. See [the platform guide](docs/platforms.md) for precise extraction, setup, permissions and examples. The portable tool uses direct IPv4 HTTPS with certificate validation, fixed resolver UDP/TCP queries, and the same minimized public report schema. It does not use HTTP proxy settings, so comparisons with Windows curl require care.

## Features

| Feature | Description |
|---|---|
| Desktop launcher | Double-click the CMD launcher to open the Windows Forms GUI |
| Interactive PowerShell | Automatic baseline, preset, custom and public DNS-only modes |
| Presets | Gaming, Rockstar, social media, messaging, news, streaming; explicitly selected |
| Connectivity stages | System DNS A records, TCP, TLS, HTTPS status, timing, optional direct IPv4/443 |
| Public DNS diagnostics | One UDP-only and one TCP-only A-record query per fixed public resolver |
| Optional HTTPS DNS endpoint check | HTTP reachability only, not a DoH DNS query |
| Local network information | Windows, PowerShell and timezone; interface, local IPv4, gateway, system DNS and manually supplied public IP only if requested |
| Report export | Private TXT, JSON, Markdown, HTML; separately minimized public JSON/Markdown |
| Community reporting | Preview exact public report, copy it and open the repository's issue form; submit yourself |
| Public dashboard | Reviewed observations, filterable by country, ISP, ASN, host, date and result |

<p align="center"><img src="assets/gui-preview.svg" alt="Illustrative layout of the Windows graphical launcher" width="100%"></p>
<p align="center"><em>Interface illustration, not an actual runtime screenshot. Windows runtime validation is pending.</em></p>

## How to test

The automatic baseline checks a small set of reference websites and public DNS resolvers. It cannot discover every blocked website. Select a relevant preset or enter specific hostnames (up to 12) and individual IPv4 addresses (up to 8). Input hostnames only, not full URLs, wildcards, ranges or ports. HTTPS uses IPv4 and port 443, with no redirects or response-body storage. Direct TCP tests use port 443 only. Every run is user-initiated and bounded; there are no scheduled scans, port sweeps or background monitoring.

For direct programmatic use, import the module and choose the targets yourself:

```powershell
Import-Module .\app\Toolkit.psm1 -Force
$report = Invoke-NrtDiagnostic -TargetHost 'example.com','www.google.com' -CheckResolvedIPs -TestPublicDns
ConvertTo-NrtText $report
Export-NrtReports -Report $report
```

The original v0.1.0 scripts remain available for compatibility, including `Full-Test.ps1`, `DNS-Test.ps1`, `TCP-Test.ps1`, `TLS-Test.ps1`, `HTTPS-Test.ps1`, `Direct-IP-Test.ps1` and `examples/Rockstar-Test.ps1`. Their text output uses the original version label. For the new report format, use the launcher or module.

## What results mean

- A DNS answer is not proof that the service is accessible or that the answer is correct.
- A TCP failure may result from routing, server-side restrictions, firewalls, filtering or other faults. A DNS failure and TCP failure are not equivalent.
- A completed TLS handshake is not a successful game login.
- HTTP 301, 403, 404, 451 or 503 is still an HTTP response. 451 can be a clue of legal restriction, not definitive proof.
- UDP or TCP public DNS failure does not prove a resolver is deliberately blocked. An optional HTTPS endpoint response is not a functional DoH test.
- DNS answers, proxies and CDN destinations can differ between checks. Compare independent networks with the same targets, times and test settings.

See [interpretation guide](docs/interpretation.md) and [privacy and sharing](docs/privacy-and-sharing.md).

## Community evidence

Use **Preview & share** in the launcher (CLI option 7). The minimized public report excludes raw network interface details, local or public source IPs, peer IPs, explicit direct-IP targets and your private report label. It includes the hostnames tested and any optional country/ISP/ASN you entered. Review these carefully: even a hostname may be sensitive. GitHub issues are public, and your GitHub account is associated with your issue.

The launcher copies the reviewed report and opens a GitHub issue; it does not post it or need a GitHub token. The maintainer reviews submissions before adding suitable observations to the [dashboard dataset](docs/data/reports.json). The public dashboard does not automatically ingest untrusted issues.

- [Dashboard source](docs/index.html)
- [Dashboard setup and moderation](docs/pages-and-moderation.md)
- [Submit a report](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/issues/new?template=connectivity-report.md)
- [Contributing](CONTRIBUTING.md)

## Origin, license and status

Founded by Mustafa Hasan. The [Rockstar Games investigation in Iraq](docs/iraq-case-study.md) is the first case study. The two initial public OONI observations are included as anomalies from one network, not confirmed blocks. Independent of Rockstar Games, Take-Two, OONI and RIPE NCC.

MIT license. This is v0.3.0 cross-platform preview. Source and build instructions are public. The Windows executable is unsigned; the underlying PowerShell script policy remains unchanged. Linux and Termux use Python 3 without dependencies. Offline tests and Windows package verification are part of GitHub Actions; visual GUI and Android device testing are still pending. GitHub Pages must be enabled in the repository settings for the dashboard to go live.
