from pathlib import Path
import json
import tempfile
import unittest
import zipfile
from scripts import review_pstack as review


class Update(unittest.TestCase):
    def test_snapshot(self):
        original = review.LOCK.read_bytes()
        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / "candidate.zip"
            revision = "a" * 40
            for change in (False, True):
                with zipfile.ZipFile(archive, "w") as z:
                    for f in json.loads(original)["files"]:
                        name = f["path"]
                        data = (review.VENDOR / "pstack" / name).read_bytes()
                        if name != "LICENSE" or change:
                            data += b"\n"
                        z.writestr(f"plugins-{revision}/pstack/{name}", data)
                checksum = review.digest(archive.read_bytes())
                if change:
                    with self.assertRaisesRegex(ValueError, "License"):
                        review.proposal(archive, checksum, revision)
                else:
                    with self.assertRaisesRegex(ValueError, "checksum"):
                        review.proposal(archive, "0" * 64, revision)
                    self.assertTrue(review.proposal(archive, checksum, revision)["changed"])
            self.assertEqual(original, review.LOCK.read_bytes())
