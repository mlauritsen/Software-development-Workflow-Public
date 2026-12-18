"""Defensive scan adapter tests with synthetic reports. No network or credentials."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "templates/devsecops"))
import scan

REV = "b" * 40
EMPTY = {"SchemaVersion": 2, "Results": []}
CLEAN = {"errors": [], "results": [], "paths": {"scanned": ["main.py"]}}
BOM = {"bomFormat": "CycloneDX", "specVersion": "1.5", "metadata": {}}


class Pipeline(unittest.TestCase):
    def test_cache_is_separate_from_read_only_input(self):
        command = scan.container("/code", "trivy", scan.TRIVY, "/scratch")
        self.assertIn("type=bind,src=/code,dst=/src,readonly", command)
        self.assertIn("type=bind,src=/scratch,dst=/cache", command)
        self.assertIn("TRIVY_CACHE_DIR=/cache", command)
        with patch.object(scan.os, "getuid", return_value=1001, create=True), patch.object(
            scan.os, "getgid", return_value=1002, create=True
        ):
            linux = scan.container("/code", "trivy", scan.TRIVY, "/scratch")
        self.assertEqual(linux[linux.index("--user") + 1], "1001:1002")
        self.assertIn("HOME=/cache", linux)
        self.assertNotIn("TRIVY_CACHE_DIR=/cache", scan.container("/code", "trivy", scan.TRIVY))

    def test_progress_is_safe(self):
        with patch("builtins.print") as output:
            self.run_gate([PermissionError("sensitive detail"), CLEAN, BOM])
        messages = [str(call.args[0]) for call in output.call_args_list]
        self.assertTrue(any(s.startswith("Starting Semgrep") for s in messages))
        self.assertTrue(any("Trivy sbom finished" in s for s in messages))
        self.assertFalse(any("sensitive detail" in s for s in messages))

    def run_gate(self, reports, names=("main.py",), exceptions=()):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        out = Path(tmp.name) / "out"
        with patch.object(scan, "run_json", side_effect=reports) as runner:
            ok = scan.assess(Path(tmp.name), out, REV, names, exceptions, False)
        data = json.loads((out / "security-report.json").read_text())
        self.assertEqual(data["passed"], ok)
        self.assertEqual(data["sourceRevision"], REV)
        return data, out, runner

    def test_python_and_node_enable_language_rules_and_baseline(self):
        data, out, runner = self.run_gate([dict(CLEAN, paths={"scanned": ["main.py", "a.ts"]}), EMPTY, BOM], ["main.py", "a.ts"])
        self.assertTrue(data["passed"])
        self.assertIn("p/python", str(runner.call_args_list[0]))
        self.assertIn("p/typescript", str(runner.call_args_list[0]))
        self.assertEqual(set(data["checks"]), {"sast", "secrets", "licenses", "dependencies", "iac", "sbom"})
        self.assertTrue((out / "sbom.cdx.json").is_file())

    def test_scanner_only_and_missing_packages_do_not_prove_coverage(self):
        partial = dict(CLEAN, paths={"scanned": [".devsecops/scan.py"]})
        data, _, _ = self.run_gate([partial, EMPTY, BOM], ["main.py", "requirements.txt"])
        for key in ("sast", "dependencies", "licenses", "sbom"):
            self.assertEqual(data["checks"][key], "failed")

    def test_manifest_inventory_is_verified(self):
        packages = dict(EMPTY, Results=[{"Target": "requirements.txt", "Packages": [{"Name": "fixture"}]}])
        bom = dict(BOM, components=[{"name": "fixture"}])
        data, _, _ = self.run_gate([CLEAN, packages, bom], ["main.py", "requirements.txt"])
        self.assertTrue(data["passed"])
        self.assertEqual(data["coverage"]["scannedManifests"], 1)

    def test_named_pip_manifest_and_test_directory(self):
        name = "requirements-robot.txt"
        script = "tests/fixture.py"
        packages = dict(EMPTY, Results=[{"Target": name, "Packages": [{"Name": "fixture"}]}])
        bom = dict(BOM, components=[{"name": "fixture"}])
        data, _, runner = self.run_gate(
            [dict(CLEAN, paths={"scanned": [script]}), packages, bom], [script, name]
        )
        self.assertTrue(data["passed"])
        for call in runner.call_args_list[1:]:
            command = call.args[0]
            self.assertIn("--file-patterns", command)
            self.assertIn(r"pip:(^|/)requirements[^/]*\.txt$", command)
        with tempfile.TemporaryDirectory() as tmp:
            export = Path(tmp)
            scan.prepare_source_scan(export)
            ignore = export / ".semgrepignore"
            self.assertEqual(ignore.read_bytes(), b"")
            ignore.write_text("local-rule")
            scan.prepare_source_scan(export)
            self.assertEqual(ignore.read_text(), "local-rule")

    def test_records_only_revision(self):
        def history(*args):
            if args[0] == "rev-parse":
                return "false"
            self.assertIn(":(exclude)records", args)
            return REV
        self.assertEqual(scan.source_revision(history), REV)
        with self.assertRaises(ValueError):
            scan.source_revision(lambda *args: "true")

    def test_missing_tools_partial_scans_and_invalid_reports_block(self):
        for bad in (OSError("missing"), {}, dict(CLEAN, errors=[{}]), dict(CLEAN, paths={"scanned": []})):
            data, _, _ = self.run_gate([bad, EMPTY, BOM])
            self.assertFalse(data["passed"])
        for bad in ({}, {"SchemaVersion": 2, "Results": "bad"}):
            data, _, _ = self.run_gate([CLEAN, bad, BOM])
            self.assertFalse(data["passed"])
        data, _, _ = self.run_gate([CLEAN, EMPTY, {}])
        self.assertFalse(data["passed"])

    def test_findings_generate_redacted_deduplicated_records(self):
        finding = {"RuleID": "sample-secret", "Severity": "HIGH", "Match": "never-include"}
        trivy = dict(EMPTY, Results=[{"Target": "test.py", "Secrets": [finding, finding]}])
        data, out, _ = self.run_gate([CLEAN, trivy, BOM])
        self.assertFalse(data["passed"])
        items = list(out.glob("records/WI-*/work-item.md"))
        self.assertEqual(len(items), 1)
        self.assertNotIn("never-include", items[0].read_text() + json.dumps(data))
        self.assertIn(REV, items[0].read_text())

    def test_severity_and_scoped_expiring_exception(self):
        trivy = dict(EMPTY, Results=[{"Target": "lock", "Vulnerabilities": [
            {"VulnerabilityID": "TEST-1", "Severity": "HIGH", "PkgName": "test"}]}])
        data, _, _ = self.run_gate([CLEAN, trivy, BOM])
        self.assertFalse(data["passed"])
        exception = {"fingerprint": data["findings"][0]["fingerprint"], "owner": "fixture",
                     "approval": "review-1", "reason": "test", "expires": "2099-01-01"}
        for change in ({"expires": "2000-01-01"}, {"approval": ""}, {"fingerprint": "wrong"}):
            result, _, _ = self.run_gate([CLEAN, trivy, BOM], exceptions=[{**exception, **change}])
            self.assertFalse(result["passed"])
        result, _, _ = self.run_gate([CLEAN, trivy, BOM], exceptions=[exception])
        self.assertTrue(result["passed"])
        self.assertTrue(result["findings"][0]["excepted"])

    def test_missing_required_image_scan_blocks(self):
        data, _, _ = self.run_gate([CLEAN, EMPTY, BOM], ["app/Dockerfile"])
        self.assertFalse(data["passed"])
        self.assertEqual(data["checks"]["image"], "failed")


if __name__ == "__main__":
    unittest.main()
