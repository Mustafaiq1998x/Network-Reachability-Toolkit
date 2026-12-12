"""Offline checks for Linux / Termux portable CLI."""
import json
import pathlib
import struct
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "portable"))
import nrt


class PortableTests(unittest.TestCase):
    def test_validation(self):
        self.assertEqual(nrt.targets(["Example.COM,example.com"]), ["example.com"])
        self.assertRaises(ValueError, nrt.targets, ["https://example.com/"])
        self.assertRaises(ValueError, nrt.targets, ["*.example.com"])
        self.assertRaises(ValueError, nrt.addresses, ["8.8.8.0/24"])
        self.assertRaises(ValueError, nrt.addresses, ["127.0.0.1"])
        for name in nrt.PRESETS:
            self.assertTrue(nrt.preset(name))

    def test_dns_reply(self):
        q = nrt.dns_query()
        ident = struct.unpack("!H", q[:2])[0]
        response = struct.pack("!HHHHHH", ident, 0x8180, 1, 1, 0, 0)
        self.assertEqual(nrt.dns_status(q, response), "PASS")
        self.assertEqual(nrt.dns_status(q, b"bad"), "INVALID_REPLY")
        self.assertEqual(nrt.dns_status(q, struct.pack("!HHHHHH", ident, 0x8380, 1, 1, 0, 0)), "TRUNCATED")

    def test_failure_stages(self):
        row = dict(DNS="PASS", TCP="PASS", TLS="PASS", HTTP="404")
        self.assertEqual(nrt.classify(row), "HTTP_RESPONSE")
        row["HTTP"] = "000"
        self.assertEqual(nrt.classify(row), "HTTP_NO_RESPONSE")
        row["TLS"] = "FAIL"
        self.assertEqual(nrt.classify(row), "TLS_NOT_ESTABLISHED")
        row["TCP"] = "TIMEOUT"
        self.assertEqual(nrt.classify(row), "TCP_NOT_ESTABLISHED")
        row["DNS"] = "FAIL"
        self.assertEqual(nrt.classify(row), "DNS_OR_CONNECTION_FAILURE")

    def test_public_report_and_exports(self):
        row = dict(Host="example.com", DNS="PASS", IPv4=["8.8.8.8"], PeerIP="8.8.8.8",
                   TCP="FAIL", TLS="N/A", HTTP="000", DirectTCP="NOT_TESTED",
                   Stage="TCP_NOT_ESTABLISHED")
        report = dict(Version=nrt.VERSION, StartedUTC="2026-12-12T05:54:23Z",
                      Country="IQ", ISP="Example ISP", ASN="AS64500",
                      Network={"LocalAddresses": ["10.0.0.4"], "Private": "<script>private</script>"},
                      Targets=[row, dict(row, Host="private.local")],
                      DirectIPv4=[{"Address": "9.9.9.9"}], PublicDNS=[])
        public = nrt.public_report(report)
        self.assertEqual(len(public["targets"]), 1)
        raw = json.dumps(public)
        for forbidden in ("private.local", "10.0.0.4", "8.8.8.8", "9.9.9.9", "script"):
            self.assertNotIn(forbidden, raw)
        with tempfile.TemporaryDirectory() as tmp:
            out = nrt.export(report, tmp)
            self.assertEqual(len(list(out.iterdir())), 6)
            self.assertNotIn("<script>private</script>", (out / "report.private.html").read_text())
            self.assertEqual(json.loads((out / "report.public.json").read_text())["schema"], "nrt-public-v1")

    def test_private_host_not_contacted(self):
        with patch.object(nrt, "get_ipv4", return_value=("PASS", ["127.0.0.1"])), patch.object(nrt.socket, "socket") as sock:
            result = nrt.check_host("example.com", 1)
            self.assertEqual(result["TCP"], "SKIPPED_NON_PUBLIC")
            sock.assert_not_called()


if __name__ == "__main__":
    unittest.main()
