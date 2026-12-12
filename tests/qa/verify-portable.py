"""Verify the real exported report without publishing it."""
import json
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
reports = sorted(root.glob("NRT-*/report.public.json"))
assert len(reports) == 1, "Expected one public report"
p = reports[0]
r = json.loads(p.read_text(encoding="utf-8-sig"))
assert r["schema"] == "nrt-public-v1"
assert r["tool_version"] == "0.3.0"
assert {x["host"] for x in r["targets"]} == {"example.com"}
assert len(r["public_dns"]) == 5
assert len(list(p.parent.iterdir())) == 6
assert set(r) == {"schema","tool_version","date_utc","country","isp","asn","source","targets","public_dns"}
assert not any(k in r["targets"][0] for k in ("IPv4","PeerIP","LocalAddresses"))
print("PASS: real CLI report, six export files, public schema and privacy whitelist")
print(json.dumps({"targets":r["targets"],"public_dns":r["public_dns"]}, indent=2))
if not any(x["http"] != "000" for x in r["targets"]):
    print("NOTE: No HTTP response on this runner; completion is not proof of reachability.")
