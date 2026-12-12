# Contributing

Thank you for helping improve Network Reachability Toolkit, founded by Mustafa Hasan.

## Report a connection observation

1. Run a small, relevant test from your own connection.
2. Select **Preview & share**, review the entire minimized report, then copy and open the GitHub issue form.
3. Paste your report, add optional non-sensitive context, and submit under your own GitHub account.
4. Never publish your source IP, local gateway, router configuration, account credentials, tokens, private domains, or unredacted logs/screenshots.
5. Say what happened, not who caused it. Repeat comparable measurements when possible and explain limitations.

The maintainer reviews reports; the public dashboard is a curated dataset, not an automatic list of blocked sites. See [moderation guide](docs/pages-and-moderation.md).

## Code changes

Use a branch and pull request. Keep changes small, reproducible and respectful of privacy. Diagnostics are user-initiated, one-off, bounded, and do not modify network configuration. Do not introduce port-range scans, credential collection, silent telemetry, continuous monitoring, automatic uploads or mandatory external metadata lookups.

Run `tests/Smoke-Test.ps1` and validate GUI/CLI behavior on Windows before claiming runtime success. Document PowerShell/Windows versions and reproducible failures. No live network checks are required for the smoke test.

All contributions are licensed under MIT.
