#!/usr/bin/env python3
"""Network Reachability Toolkit: bounded, user-initiated diagnostics.
SPDX-License-Identifier: MIT
Founded by Mustafa Hasan (@Mustafaiq1998x).
"""
import argparse
import datetime as dt
import html
import http.client
import ipaddress
import json
import os
from pathlib import Path
import platform
import re
import secrets
import shutil
import socket
import ssl
import struct
import subprocess
import sys
import time
import uuid

VERSION = "0.3.0"
ROOT = Path(__file__).resolve().parent.parent
REPO = "https://github.com/Mustafaiq1998x/Network-Reachability-Toolkit"
ISSUE = REPO + "/issues/new?template=connectivity-report.md"
PRESETS = ("baseline", "rockstar", "gaming", "social-media", "messaging", "news", "streaming")
RESOLVERS = (("Cloudflare", "1.1.1.1"), ("Google", "8.8.8.8"), ("Quad9", "9.9.9.9"),
             ("OpenDNS", "208.67.222.222"), ("AdGuard", "94.140.14.14"))
HOST_RE = re.compile(r"(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$")
PRIVATE_SUFFIX = (".local", ".internal", ".lan", ".home", ".test", ".invalid", ".example", ".localhost", ".arpa")


def now():
    return dt.datetime.now(dt.timezone.utc).isoformat()


def targets(values):
    out = []
    for value in values:
        for host in re.split(r"[\s,;]+", value.strip()):
            host = host.lower().rstrip(".")
            if not host:
                continue
            if len(host) > 253 or not HOST_RE.fullmatch(host) or re.fullmatch(r"[0-9.]+", host):
                raise ValueError("Use DNS hostnames only, no URLs, ports, IP ranges or wildcards: " + host)
            if host not in out:
                out.append(host)
    if len(out) > 12:
        raise ValueError("At most 12 hostnames per run.")
    return out


def addresses(values):
    result = []
    for value in values:
        for address in re.split(r"[\s,;]+", value.strip()):
            if not address:
                continue
            ip = ipaddress.IPv4Address(address)
            if not ip.is_global:
                raise ValueError("Only individual public IPv4 destinations are supported.")
            if str(ip) not in result:
                result.append(str(ip))
    if len(result) > 8:
        raise ValueError("At most 8 individual IPv4 addresses per run.")
    return result


def preset(name):
    if name not in PRESETS:
        raise ValueError("Unknown preset.")
    return targets(json.loads((ROOT / "presets" / (name + ".json")).read_text(encoding="utf-8"))["targets"])


def metadata(country="", isp="", asn=""):
    country = country.strip().upper()
    isp = isp.strip()
    asn = asn.strip().upper()
    if country and not re.fullmatch("[A-Z]{2}", country):
        raise ValueError("Country must be a two-letter code.")
    if len(isp) > 80 or any(not (c.isalnum() or c in " .(),&-") for c in isp):
        raise ValueError("ISP must be a short plain-text provider name.")
    if asn and not re.fullmatch(r"(?:AS)?[0-9]{1,10}", asn):
        raise ValueError("ASN must be a number or AS number.")
    if asn and not asn.startswith("AS"):
        asn = "AS" + asn
    return country, isp, asn


def get_ipv4(host):
    try:
        records = socket.getaddrinfo(host, 443, socket.AF_INET, socket.SOCK_STREAM)
        ips = list(dict.fromkeys(r[4][0] for r in records))
        return ("PASS" if ips else "NO_A"), ips
    except OSError:
        return "FAIL", []


def direct_tcp(ip, timeout):
    if not ipaddress.IPv4Address(ip).is_global:
        return "SKIPPED_NON_PUBLIC"
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
            s.settimeout(timeout)
            s.connect((ip, 443))
        return "PASS"
    except (TimeoutError, socket.timeout):
        return "TIMEOUT"
    except OSError:
        return "FAIL"


def classify(row):
    if re.fullmatch(r"[1-5][0-9]{2}", str(row["HTTP"])):
        return "HTTP_RESPONSE"
    if row["TCP"] == "PASS":
        return "HTTP_NO_RESPONSE" if row["TLS"] == "PASS" else "TLS_NOT_ESTABLISHED"
    if row["DNS"] != "PASS":
        return "DNS_OR_CONNECTION_FAILURE"
    return "TCP_NOT_ESTABLISHED" if row["TCP"] in ("FAIL", "TIMEOUT") else "UNKNOWN"


def check_host(host, timeout, check_direct=False):
    started = time.monotonic()
    dns, ips = get_ipv4(host)
    row = dict(Host=host, DNS=dns, IPv4=ips, PeerIP="", TCP="NOT_TESTED",
               TLS="N/A", HTTP="000", CurlExit=None, DirectTCP="NOT_TESTED",
               Stage="UNKNOWN", Seconds=0, Error="")
    public_ips = [ip for ip in ips if ipaddress.IPv4Address(ip).is_global]
    if public_ips:
        ip = public_ips[0]
        if check_direct:
            row["DirectTCP"] = direct_tcp(ip, timeout)
        raw = None
        secure = None
        try:
            raw = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            raw.settimeout(timeout)
            raw.connect((ip, 443))
            row["TCP"] = "PASS"
            row["PeerIP"] = ip
            context = ssl.create_default_context()
            secure = context.wrap_socket(raw, server_hostname=host)
            row["TLS"] = "PASS"
            secure.settimeout(timeout)
            request = ("GET / HTTP/1.1\r\nHost: " + host +
                       "\r\nUser-Agent: Network-Reachability-Toolkit/" + VERSION +
                       "\r\nConnection: close\r\nAccept: */*\r\n\r\n")
            secure.sendall(request.encode("ascii"))
            response = http.client.HTTPResponse(secure)
            try:
                response.begin()
                row["HTTP"] = str(response.status)
            finally:
                response.close()
        except (OSError, ValueError, http.client.HTTPException) as exc:
            row["Error"] = type(exc).__name__
            if row["TCP"] != "PASS":
                row["TCP"] = "TIMEOUT" if isinstance(exc, TimeoutError) else "FAIL"
            elif row["TLS"] != "PASS":
                row["TLS"] = "FAIL"
        finally:
            if secure is not None:
                secure.close()
            if raw is not None:
                raw.close()
    elif ips:
        row["TCP"] = "SKIPPED_NON_PUBLIC"
        row["Error"] = "No public IPv4 answer"
    row["Stage"] = classify(row)
    row["Seconds"] = round(time.monotonic() - started, 3)
    return row


def dns_query():
    ident = secrets.randbelow(65536)
    question = b"\x07example\x03com\x00\x00\x01\x00\x01"
    return struct.pack("!HHHHHH", ident, 0x0100, 1, 0, 0, 0) + question


def dns_status(query, answer):
    if len(answer) < 12:
        return "INVALID_REPLY"
    ident, flags, questions, count, _, _ = struct.unpack("!HHHHHH", answer[:12])
    if ident != struct.unpack("!H", query[:2])[0] or not flags & 0x8000 or questions != 1:
        return "INVALID_REPLY"
    if flags & 0x0200:
        return "TRUNCATED"
    if flags & 0x000F:
        return "RCODE_" + str(flags & 0x000F)
    return "PASS" if count else "NO_ANSWER"


def read_exact(sock, length):
    data = bytearray()
    while len(data) < length:
        part = sock.recv(length - len(data))
        if not part:
            raise OSError("Truncated DNS frame")
        data.extend(part)
    return bytes(data)


def check_dns(address, protocol, timeout):
    query = dns_query()
    try:
        kind = socket.SOCK_DGRAM if protocol == "udp" else socket.SOCK_STREAM
        with socket.socket(socket.AF_INET, kind) as s:
            s.settimeout(timeout)
            s.connect((address, 53))
            if protocol == "udp":
                s.send(query)
                reply = s.recv(4096)
            else:
                s.sendall(struct.pack("!H", len(query)) + query)
                length = struct.unpack("!H", read_exact(s, 2))[0]
                if length < 12 or length > 4096:
                    return "INVALID_REPLY"
                reply = read_exact(s, length)
        return dns_status(query, reply)
    except OSError:
        return "NO_REPLY"


def dns_results(timeout):
    return [dict(Resolver=name, Address=ip, UDP53=check_dns(ip, "udp", timeout),
                 TCP53=check_dns(ip, "tcp", timeout), DoHEndpoint="NOT_TESTED")
            for name, ip in RESOLVERS]


def network_info(include):
    data = dict(OS=platform.system(), Kernel=platform.release(), Python=platform.python_version(),
                TimeZone=dt.datetime.now().astimezone().tzname(), PrivateDetailsIncluded=bool(include))
    if include:
        try:
            data["Interfaces"] = [name for _, name in socket.if_nameindex()]
        except (OSError, AttributeError):
            data["Interfaces"] = []
        paths = [Path("/etc/resolv.conf")]
        if os.environ.get("PREFIX"):
            paths.append(Path(os.environ["PREFIX"]) / "etc/resolv.conf")
        data["ResolverConfig"] = []
        for path in paths:
            try:
                with path.open(encoding="utf-8", errors="replace") as f:
                    data["ResolverConfig"] += [line.strip() for line in f.read(16384).splitlines()
                                               if line.lstrip().startswith("nameserver ")]
            except OSError:
                continue
        if shutil.which("ip"):
            for key, args in (("LocalAddresses", ["ip", "-j", "address", "show"]),
                              ("DefaultRoutes", ["ip", "-j", "route", "show", "default"])):
                try:
                    output = subprocess.run(args, capture_output=True, text=True, timeout=3, check=True)
                    data[key] = json.loads(output.stdout)
                except (OSError, ValueError, subprocess.SubprocessError):
                    data[key] = []
    return data


def run(hosts, ips, public_dns=False, check_direct=False, include_network=False,
        country="", isp="", asn="", timeout=5):
    hosts = targets(hosts)
    ips = addresses(ips)
    country, isp, asn = metadata(country, isp, asn)
    if not 1 <= timeout <= 20:
        raise ValueError("Timeout must be between 1 and 20 seconds per socket operation.")
    if not (hosts or ips or public_dns):
        raise ValueError("Choose at least one test.")
    started = now()
    rows = []
    for host in hosts:
        print("Checking " + host + " ...", file=sys.stderr)
        rows.append(check_host(host, timeout, check_direct))
    explicit = [dict(Address=ip, Port=443, TCP=direct_tcp(ip, timeout)) for ip in ips]
    resolvers = dns_results(timeout) if public_dns else []
    return dict(Schema="nrt-local-v2", Version=VERSION, StartedUTC=started,
                FinishedUTC=now(), Country=country, ISP=isp, ASN=asn, Label="Local connection",
                Network=network_info(include_network), Targets=rows, DirectIPv4=explicit,
                PublicDNS=resolvers, Timeouts={"SocketSeconds": timeout},
                Method="Direct IPv4 HTTPS with verified TLS; no redirects, no proxy, headers only")


def public_report(report):
    rows = []
    for row in report["Targets"]:
        host = row["Host"]
        if host.endswith(PRIVATE_SUFFIX) or not any(ipaddress.IPv4Address(x).is_global for x in row["IPv4"]) and row["IPv4"]:
            continue
        rows.append(dict(host=host, dns=row["DNS"], tcp=row["TCP"], tls=row["TLS"],
                         http=row["HTTP"], direct_tcp=row["DirectTCP"], stage=row["Stage"],
                         curl_exit=None))
    dns = [dict(resolver=r["Resolver"], udp53=r["UDP53"], tcp53=r["TCP53"],
                doh_endpoint=r["DoHEndpoint"]) for r in report["PublicDNS"]]
    return dict(schema="nrt-public-v1", tool_version=report["Version"],
                date_utc=report["StartedUTC"][:10], country=report["Country"],
                isp=report["ISP"], asn=report["ASN"], source="NRT self-reported",
                targets=rows, public_dns=dns)


def markdown(public):
    fence = chr(96) * 3
    return ("## Connectivity observation (not a confirmed block)\n\n"
            "I reviewed this report and chose to share it publicly. This is a self-reported measurement.\n\n"
            + fence + "json\n" + json.dumps(public, ensure_ascii=False, indent=2) + "\n" + fence + "\n")


def text_report(report):
    lines = ["NETWORK REACHABILITY TOOLKIT | " + VERSION, "Founder: Mustafa Hasan (@Mustafaiq1998x)",
             "UTC: " + report["StartedUTC"],
             "Country / ISP / ASN: " + " / ".join(report[k] or "-" for k in ("Country", "ISP", "ASN")),
             "", "HOST                                    DNS       TCP       TLS       HTTP  STAGE"]
    for row in report["Targets"]:
        lines.append("{:<39} {:<9} {:<9} {:<9} {:<5} {}".format(
            row["Host"], row["DNS"], row["TCP"], row["TLS"], row["HTTP"], row["Stage"]))
    if report["DirectIPv4"]:
        lines += ["", "Direct IPv4 (443)"] + [str(x) for x in report["DirectIPv4"]]
    if report["PublicDNS"]:
        lines += ["", "Public DNS (example.com A; independent UDP and TCP queries)"]
        lines += ["{:<12} {:<15} UDP {:<14} TCP {}".format(
            r["Resolver"], r["Address"], r["UDP53"], r["TCP53"]) for r in report["PublicDNS"]]
    lines += ["", "A timeout is not proof of censorship. HTTP status is not a game login test.",
              "Local network details and destination IPs are private; see JSON report."]
    return "\n".join(lines) + "\n"


def export(report, parent):
    folder = Path(parent).expanduser() / ("NRT-" + dt.datetime.now().strftime("%Y%m%d-%H%M%S") + "-" + uuid.uuid4().hex[:8])
    folder.mkdir(parents=True, mode=0o700, exist_ok=False)
    private = json.dumps(report, ensure_ascii=False, indent=2)
    public = public_report(report)
    txt = text_report(report)
    fence = chr(96) * 3
    files = {"report.private.json": private + "\n", "report.private.txt": txt,
             "report.private.md": "# Private connectivity report\n\n" + fence + "\n" + txt + fence + "\n",
             "report.private.html": "<!doctype html><meta charset='utf-8'><title>Private NRT report</title><h1>Private connectivity report</h1><pre style='white-space:pre-wrap'>" + html.escape(txt + "\n" + private) + "</pre>",
             "report.public.json": json.dumps(public, ensure_ascii=False, indent=2) + "\n",
             "report.public.md": markdown(public)}
    for name, content in files.items():
        path = folder / name
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(content)
    return folder


def yes(prompt):
    return input(prompt + " [y/N]: ").strip().lower() in ("y", "yes")


def share(report):
    print(markdown(public_report(report)))
    print("Review every hostname and metadata value. GitHub issues are public and linked to your account.")
    if yes("Open the issue form to submit the reviewed text yourself?"):
        if shutil.which("termux-open-url"):
            subprocess.run(["termux-open-url", ISSUE], check=False)
        elif shutil.which("xdg-open"):
            subprocess.run(["xdg-open", ISSUE], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        print("Copy the Markdown above or report.public.md into:\n" + ISSUE)
        print("Nothing was uploaded by this program.")


def interactive():
    last = None
    while True:
        print("\nNETWORK REACHABILITY TOOLKIT | " + VERSION)
        print("[1] Automatic baseline  [2] Preset  [3] Custom  [4] DNS only")
        print("[5] View last report    [6] Export  [7] Review & share  [0] Exit")
        choice = input("Select: ").strip()
        try:
            if choice == "0":
                return 0
            if choice in ("1", "2", "3", "4"):
                hosts, ips, dns, direct = [], [], False, False
                if choice == "1":
                    hosts, dns, direct = preset("baseline"), True, True
                elif choice == "2":
                    print(" / ".join(PRESETS))
                    hosts = preset(input("Preset: ").strip().lower())
                    dns, direct = yes("Public DNS checks?"), yes("Direct resolved IPv4 check?")
                elif choice == "3":
                    hosts = targets([input("Hostnames (comma separated): ")])
                    ips = addresses([input("Individual public IPv4 addresses (optional): ")])
                    dns, direct = yes("Public DNS checks?"), yes("Direct resolved IPv4 check?")
                else:
                    dns = True
                country = input("Country code (optional): ")
                isp = input("ISP (optional): ")
                asn = input("ASN (optional): ")
                local = yes("Include local network details in private reports?")
                print("Hosts:", ", ".join(hosts) or "-", "| Explicit IPs:", ", ".join(ips) or "-", "| Public DNS:", dns)
                if not yes("Start these one-off network requests?"):
                    continue
                last = run(hosts, ips, dns, direct, local, country, isp, asn)
                print(text_report(last))
            elif choice in ("5", "6", "7"):
                if last is None:
                    print("Run a test first.")
                elif choice == "5":
                    print(text_report(last))
                elif choice == "6":
                    print("Saved:", export(last, input("Export folder (default ./reports): ").strip() or "./reports"))
                else:
                    share(last)
        except (ValueError, OSError) as exc:
            print("Error:", exc, file=sys.stderr)
        except KeyboardInterrupt:
            print("\nCancelled.")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", action="version", version=VERSION)
    parser.add_argument("--preset", choices=PRESETS)
    parser.add_argument("--host", nargs="+", default=[])
    parser.add_argument("--ip", nargs="+", default=[])
    parser.add_argument("--dns", action="store_true", help="One UDP and one TCP query per fixed public resolver")
    parser.add_argument("--direct", action="store_true", help="One direct TCP 443 check of first public IPv4 answer")
    parser.add_argument("--network-info", action="store_true", help="Optional private local interface details")
    parser.add_argument("--country", default="")
    parser.add_argument("--isp", default="")
    parser.add_argument("--asn", default="")
    parser.add_argument("--timeout", type=int, default=5)
    parser.add_argument("--output", help="Parent directory for local reports")
    parser.add_argument("--share", action="store_true", help="Review and optionally open the public GitHub issue form")
    args = parser.parse_args(argv)
    if not (args.preset or args.host or args.ip or args.dns):
        return interactive()
    try:
        hosts = (preset(args.preset) if args.preset else []) + args.host
        report = run(hosts, args.ip, args.dns or args.preset == "baseline",
                     args.direct or args.preset == "baseline", args.network_info,
                     args.country, args.isp, args.asn, args.timeout)
        print(text_report(report))
        if args.output:
            print("Saved:", export(report, args.output))
        if args.share:
            share(report)
        return 0
    except (OSError, ValueError) as exc:
        print("Error:", exc, file=sys.stderr)
        return 2


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (KeyboardInterrupt, EOFError):
        print("\nCancelled.", file=sys.stderr)
        sys.exit(130)
