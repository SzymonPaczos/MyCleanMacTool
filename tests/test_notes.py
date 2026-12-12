"""Integration checks with an isolated workspace."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / ".agents/skills/myclean-handoff/scripts/notes.py"


class NotesTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "workspace"

    def cli(self, *args, content="", fails=False):
        result = subprocess.run([sys.executable, str(SCRIPT), *args],
                                input=content, capture_output=True, text=True,
                                env=dict(os.environ, MYCLEAN_WORKSPACE=str(self.root)))
        if fails:
            self.assertNotEqual(result.returncode, 0)
            return
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(result.stdout)

    def test_project_scope_and_history(self):
        self.assertEqual(self.cli("list", "demo"), [])
        self.assertFalse(self.root.exists())
        for kind in ("hold", "done"):
            self.cli("add", "demo", "--author", "one", "--task", "run-5",
                     "--kind", kind, "--resource", "db", content="Próba ąć")
        self.assertEqual(self.cli("list", "other"), [])
        notes = self.cli("list", "demo")
        self.assertEqual([x["kind"] for x in notes], ["hold", "done"])
        self.assertEqual(notes[0]["message"], "Próba ąć")

    def test_concurrent(self):
        def post(i):
            return self.cli("add", "demo", "--author", f"agent-{i}",
                            "--task", "build", content=f"Raport {i}")
        with ThreadPoolExecutor(max_workers=4) as executor:
            saved = list(executor.map(post, range(12)))
        notes = self.cli("list", "demo")
        self.assertEqual(len(notes), 12)
        self.assertCountEqual(notes, saved)

    def test_reject_bad_inputs(self):
        args = ["add", "demo", "--author", "one", "--task", "build"]
        self.cli("list", "../outside", fails=True)
        self.cli(*args, "--kind", "hold", content="Brak obiektu", fails=True)
        self.cli(*args, content=" ", fails=True)
        self.cli(*args, content="x" * 4001, fails=True)
        self.assertFalse(self.root.exists())

    def test_invalid_record(self):
        folder = self.root / "projects/demo/messages"
        folder.mkdir(parents=True)
        (folder / "bad.json").write_text("{}", encoding="utf-8")
        self.cli("list", "demo", fails=True)

    def test_symlink(self):
        self.root.mkdir()
        (self.root / "projects").symlink_to(self.root.parent, target_is_directory=True)
        self.cli("add", "demo", "--author", "one", "--task", "task", content="test", fails=True)
        self.assertFalse((self.root.parent / "demo").exists())


if __name__ == "__main__":
    unittest.main()
