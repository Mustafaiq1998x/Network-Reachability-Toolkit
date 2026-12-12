# Privacy and report sharing

## Local report vs. public report

The local report contains the destination hostnames, resolved and peer IP addresses, timings, status and user-supplied label. Optional private network details include interface alias, local IPv4, gateway, DNS addresses and a manually entered public IP. OS, PowerShell and timezone are included locally. No external IP or ASN lookup is performed automatically.

The public report is constructed from a whitelist: UTC date, tool version, optional country/ISP/ASN, hostname and stage/status fields, public resolver test results and source label. It excludes local-network information, source IP, peer IP, resolved IP, explicit IP targets, connection labels and machine identifiers. Obvious internal hostname suffixes are omitted, but a public-looking hostname may still be sensitive. No filter can guarantee anonymity.

Exports have names `report.private.*` and `report.public.*`. Do not upload the private files to this repository. Open the public JSON or Markdown and review the exact contents first. The tool does not post automatically; sharing copies the exact preview to the clipboard and opens the issue form. Anyone can see your public issue and GitHub username after you submit it. Clear your clipboard if necessary.

## Network requests

Tests contact the selected hostnames, resolved IPv4 addresses, explicitly entered IPv4 addresses and fixed public DNS resolvers only when chosen. All remote operators can see ordinary connection metadata. HTTPS tests may use a proxy configured for curl; the direct TCP tests do not use curl. Tests do not collect credentials, disable TLS validation, change DNS/VPN settings or store web response bodies.

The optional public resolver HTTPS check sends a HEAD request to the documented endpoint, not a DNS-over-HTTPS query. Its HTTP status only describes reachability.

## Safety and scope

Only test services relevant to your own connectivity diagnosis. Avoid sensitive targets if doing so could create personal risk. The baseline uses a short list of reference websites; topical presets are opt-in. Reports are not a definitive censorship verdict or a recommendation to circumvent restrictions.
