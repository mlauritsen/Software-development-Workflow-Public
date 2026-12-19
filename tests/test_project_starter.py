from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from scripts.project_starter import create, KIT


class Starter(unittest.TestCase):
    def test_fresh(self):
        with TemporaryDirectory() as tmp:
            path = Path(tmp) / "new project"
            create(path, "Example", "A")
            for item in ("README.md", "records/WI-001/requirements.md", "records/project-charter.md"):
                self.assertTrue((path / item).is_file(), item)
            for item in (".git", "third_party", ".workflow-evidence", "records/WI-001/ai-workflow"):
                self.assertFalse((path / item).exists(), item)
            self.assertIn("/software-workflow.json", (path / ".gitignore").read_text())
            with self.assertRaises(FileExistsError):
                create(path, "Other", "A")
            with self.assertRaises(ValueError):
                create(KIT / "nested", "Other", "A")
