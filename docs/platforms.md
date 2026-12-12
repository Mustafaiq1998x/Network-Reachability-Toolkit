# Platform guide — v0.3.0 preview

[Releases](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/releases) · [Tags](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/tags) · [Project website](https://mustafaiq1998x.github.io/Network-Reachability-Toolkit/)

All supported clients perform user-initiated, bounded diagnostics, not continuous scans. Results do not establish censorship or a responsible actor. Review public reports before sharing.

## Windows 10 and 11

Download `Network-Reachability-Toolkit-0.3.0.exe` from the [release](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/releases/tag/v0.3.0) after it is published. This is an unsigned .NET Framework launcher, with PowerShell sources embedded. Select an extraction folder, then choose graphical or interactive mode. It is not a native replacement for the PowerShell diagnostic engine. Windows PowerShell, Resolve-DnsName and curl.exe are required. No administrator privilege or execution-policy change is included.

Alternatively, download `Network-Reachability-Toolkit-0.3.0-windows.zip`, extract it, then run the bundled `Network-Reachability-Toolkit.exe` or `Launch-Toolkit.cmd`. You can inspect the PowerShell files before running them. The original script entry point remains:

```powershell
.\Launch-Toolkit.ps1
```

The EXE is unsigned. Verify its SHA-256 hash against the release checksum and inspect the source before deciding to run it. Respect device policy and OS warnings; do not disable security controls.

Build from source on Windows with the .NET Framework C# compiler:

```powershell
.\windows\Build-Windows.ps1
```

The build produces an EXE and portable ZIP in `dist/`, and verifies that the executable contains the expected source files.

## Linux

Python 3.9 or later and standard TLS certificate roots are recommended. On Debian/Ubuntu, install Python and CA certificates if needed using your normal package manager. No root privileges are needed to run the toolkit.

Download the `Network-Reachability-Toolkit-0.3.0-linux-termux.tar.gz` release asset into your working folder. Extract and run:

```bash
tar -xzf Network-Reachability-Toolkit-0.3.0-linux-termux.tar.gz
cd Network-Reachability-Toolkit-0.3.0
python3 portable/nrt.py
```

The interface offers automatic baseline, preset, custom, DNS-only, export and reviewed sharing options. To run a small explicit test without opening the menu:

```bash
python3 portable/nrt.py --host example.com www.google.com --output ./reports
```

Optional network details can be collected into the private report using `--network-info`; interface or routing data may be unavailable on some systems.

## Android through Termux

This preview uses the same Python CLI and does not ship an APK. Install Termux from its maintained distribution channels: [Termux installation information](https://github.com/termux/termux-app#installation). Then run:

```bash
pkg update
pkg install python tar
```

Download the Linux/Termux archive from the [release](https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit/releases/tag/v0.3.0) and move it into a folder accessible to Termux. For example, with explicit storage permission, Termux can access the Android Downloads directory. You may instead download the archive within Termux using a browser or another normal download method. Extract it in Termux's own home directory rather than shared storage; this keeps the private reports in the app's local area by default.

```bash
cd ~
tar -xzf Network-Reachability-Toolkit-0.3.0-linux-termux.tar.gz
cd Network-Reachability-Toolkit-0.3.0
python portable/nrt.py
```

The archive must be present in your home directory before these commands. Android may restrict interface and route inspection; the tool reports whatever the OS exposes and does not request root or elevated permissions.

## Comparing results

The Windows curl path and Python socket path differ: Python uses the first public IPv4 answer, verifies TLS and reads response headers without redirects or a proxy. DNS resolution uses the operating system. Socket timeouts are per operation, and OS DNS lookup timing may vary. A successful response is not a login test. UDP/TCP public DNS checks test response availability only, not the identity or correctness of every returned address.

Reports are local until you explicitly review and submit them through GitHub Issues. The public format omits raw network details and source/destination IP fields. Hostnames and optional country/ISP/ASN are still public when shared.

## Status

The release pipeline runs offline Python tests on Linux and PowerShell tests plus Windows launcher compilation and embedded-bundle verification. This does not substitute for visual Windows GUI tests, live network testing or real Android device testing.
