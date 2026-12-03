"""Location selection and installed-app mismatch checks; no real captures used."""
import json
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from scripts.capture_storage import capture_root, installed_status


class CaptureStorageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.config = self.base / "capture-storage.json"

    def configure(self, root):
        self.config.write_text(json.dumps({"schema_version": 1, "active_root": str(root)}))

    def test_registry_shares_one_root_across_checkouts_without_creating_it(self):
        expected = self.base / "Shared Captures"
        self.configure(expected)
        for checkout in ("main", "release-worktree"):
            self.assertEqual(expected, capture_root(self.base / checkout, self.config))
        self.assertFalse(expected.exists())

    def test_missing_registry_preserves_checkout_default(self):
        root = self.base / "checkout/PhysicalGo"
        self.assertEqual(root.resolve() / "Captures", capture_root(root, self.config))
        self.assertFalse(self.config.exists())
        self.assertFalse(root.exists())

    def test_invalid_registry_fails_instead_of_silently_writing_elsewhere(self):
        for value in (None, [], {}, {"schema_version": 2, "active_root": "/tmp/captures"},
                      {"schema_version": 1, "active_root": "relative"},
                      {"schema_version": 1, "active_root": ""},
                      {"schema_version": 1, "active_root": "/"}):
            with self.subTest(value=value):
                self.config.write_text(json.dumps(value))
                with self.assertRaises(ValueError):
                    capture_root(self.base, self.config)
        self.config.write_text("broken JSON")
        with self.assertRaises(ValueError):
            capture_root(self.base, self.config)

    def make_app(self, root):
        app = self.base / "Physical Go.app"
        contents = app / "Contents"
        contents.mkdir(parents=True, exist_ok=True)
        (contents / "Info.plist").write_bytes(plistlib.dumps({
            "PhysicalGoCaptureDirectory": str(root), "CFBundleShortVersionString": "test"}))
        return app

    def test_installed_mismatch_is_reported_without_modifying_app(self):
        expected = self.base / "shared"
        old = self.base / "old-worktree/Captures"
        app = self.make_app(old)
        info = app / "Contents/Info.plist"
        before = info.read_bytes()
        status = installed_status(expected, app)
        self.assertFalse(status["matches"])
        self.assertFalse(status["capture_root_exists"])
        self.assertEqual(before, info.read_bytes())
        self.assertFalse(old.exists())

    def test_matching_root_and_existing_alias_are_recognized(self):
        expected = self.base / "shared"
        expected.mkdir()
        alias = self.base / "alias"
        alias.symlink_to(expected, target_is_directory=True)
        self.assertTrue(installed_status(expected, self.make_app(alias))["matches"])

    def test_cli_mismatch_is_nonzero_and_root_query_is_read_only(self):
        expected = self.base / "shared"
        self.configure(expected)
        app = self.make_app(self.base / "other")
        command = [sys.executable, "-B", str(ROOT / "scripts/capture_storage.py"),
                   "--config", str(self.config)]
        result = subprocess.run(command + ["--root"], capture_output=True, text=True)
        self.assertEqual(0, result.returncode)
        self.assertEqual(str(expected), result.stdout.strip())
        result = subprocess.run(command + ["--check-installed", "--installed-app", str(app)],
                                capture_output=True, text=True)
        self.assertEqual(2, result.returncode)
        self.assertFalse(json.loads(result.stdout)["installed_app"]["matches"])
        self.assertFalse(expected.exists())


if __name__ == "__main__":
    unittest.main()
