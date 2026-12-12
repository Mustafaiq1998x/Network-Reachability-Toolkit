# Interpretation and limitations

This toolkit measures normal client-side reachability, not the cause of an access failure. There is no universal censorship classifier.

- **DNS:** An A record indicates that the resolver returned an IPv4 address, not necessarily that the address is authentic or current. DNS timeouts, missing records and changes in CDN answers have multiple explanations.
- **TCP:** A timeout or refusal may result from filtering, routing, congestion, local firewall rules, server-side restrictions or an outage. A direct-IP TCP test excludes DNS from that specific connection attempt, but cannot distinguish these causes.
- **TLS:** Nonzero curl application-connect time indicates completion of a TLS stage. If TCP succeeds but TLS does not, examine certificate, protocol and network issues before attributing the failure. This does not inspect the certificate chain separately.
- **HTTP:** Any received HTTP status indicates an HTTP response from the peer; it does not imply access to all application features. The root path may legitimately return an error. Curl exit 28 identifies timeout, not the actor responsible for it.
- **Proxy/CDN:** Curl respects applicable proxy environment configuration. Its peer may be a proxy, and the separate system DNS lookup may return another address. For comparison, note the connection context and avoid interpreting different IPs alone as manipulation.
- **Scope:** Results refer only to the tested connection and time, IPv4, and the specific hostnames or individual addresses on TCP port 443. They do not measure other ports, IPv6, UDP multiplayer traffic, authentication transactions, consoles or all subscribers of an ISP.

## Evidence checklist

Use known reachable reference sites, record dates and time zones, preserve exact commands and parameters, repeat tests, and gather independent measurements. A case study should distinguish an observed failure, a suspected mechanism and a confirmed attribution. Where available, public measurement platforms such as [OONI Explorer](https://explorer.ooni.org/) provide additional context. OONI anomaly labels may include false positives.

## Privacy and safety

The scripts do not collect credentials, packet captures, source/public IP lookup results, or response bodies; they do not upload logs automatically or modify networking. Use ordinary diagnostics only against services you are authorized to access, with a small set of explicitly selected hostnames. Avoid repetitive or high-volume requests. Before public sharing, review labels, destination information and screenshots for private details.
