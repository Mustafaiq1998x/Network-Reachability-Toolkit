# Contributing

Contributions are welcome from any country. Report a bug or propose a change through a GitHub issue; keep contributions focused on ordinary, bounded connectivity diagnostics.

Useful information for a reproducibility report:

- Date and time zone; country or broad region (optional).
- ISP and ASN if known (optional).
- Windows and PowerShell versions, command parameters and exact target hostname.
- Sanitized DNS/TCP/TLS/HTTP results and reference-site results.
- Whether a proxy is configured, without disclosing any credentials or private configuration.

Do not submit passwords, authentication tokens, account identifiers, personal addresses, private network details, or public/source IP addresses. Do not attach full launcher logs without reviewing and redacting them. Describe observed failures separately from hypotheses about censorship or attribution.

For code changes, preserve Windows PowerShell 5.1 compatibility, do not add dependencies without justification, keep network checks bounded, and do not add background monitoring, port-range scanning or automatic uploads. Test on a Windows machine before reporting successful execution.
