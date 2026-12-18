import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
from project_dashboard import decision, render


class Overview(unittest.TestCase):
    def test_snapshot(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            item = root / "records/WI-123"
            item.mkdir(parents=True)
            (item / "work-item.md").write_text("REQ-123")
            self.assertIn("No register", render(root))
            (item / "risk-register.md").write_text(
                "| RISK-001 | TODO |\n- **RISK-002** <script>alert(1)</script>\n| RISK-003 | Delay |")
            page = render(root)
            for value in ["WI-123", "no run", "Unassessed", "&lt;script&gt;", "RISK-003",
                          "Reported units unknown", "Release authorization unchecked"]:
                self.assertIn(value, page)
            self.assertNotIn("<script>alert", page)

    def test_human_decision(self):
        self.assertIn("human", decision({"status": "recorded complete"}))
        self.assertIn("security", decision({"status": "blocked", "pendingOwners": ["security"]}))
