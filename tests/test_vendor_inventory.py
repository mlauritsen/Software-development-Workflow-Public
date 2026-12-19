import io
import sys
import unittest
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from package_workflow import vendor_inventory


class Vendor(unittest.TestCase):
    def test_missing_changed_and_extra(self):
        files = {p.relative_to(ROOT).as_posix(): p.read_bytes()
                 for p in (ROOT / "third_party").rglob("*") if p.is_file()}
        files["THIRD_PARTY_NOTICES.md"] = (ROOT / "THIRD_PARTY_NOTICES.md").read_bytes()
        for name, value in [("third_party/pstack/LICENSE", None),
                            ("third_party/pstack/LICENSE", b"changed"),
                            ("third_party/unknown", b"new")]:
            with self.subTest(name=name), ZipFile(io.BytesIO(), "w") as package:
                for path, data in (files | {name: value}).items():
                    if data is not None:
                        package.writestr(path, data)
                with self.assertRaises(ValueError):
                    vendor_inventory(package)
