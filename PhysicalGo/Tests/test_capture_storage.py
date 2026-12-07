"""Location selection and installed-app mismatch checks; no real captures used."""
import hashlib
import json
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from scripts.capture_storage import capture_root, capture_storage, installed_status, mounted_volume_uuid

VOLUME_UUID = "77F3A7FC-474F-355F-AEBB-B6517A0681D2"


class CaptureStorageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.config = self.base / "capture-storage.json"

    def configure(self, root, **fields):
        self.config.write_text(json.dumps({"schema_version": 1, "active_root": str(root), **fields}))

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

    def make_app(self, root, **fields):
        app = self.base / "Physical Go.app"
        contents = app / "Contents"
        contents.mkdir(parents=True, exist_ok=True)
        (contents / "Info.plist").write_bytes(plistlib.dumps({
            "PhysicalGoCaptureDirectory": str(root), "CFBundleShortVersionString": "test", **fields}))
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

    def test_volume_registry_requires_the_exact_backing_uuid_and_pins_bytes(self):
        root = self.base / "captures"
        self.configure(root, volume_uuid=VOLUME_UUID.lower())
        with patch("scripts.capture_storage.mounted_volume_uuid", return_value=VOLUME_UUID) as probe:
            result = capture_storage(self.base, self.config, require_config=True)
        probe.assert_called_once_with(root)
        self.assertEqual(result.root, root)
        self.assertEqual(result.volume_uuid, VOLUME_UUID)
        self.assertEqual(result.config_sha256, hashlib.sha256(self.config.read_bytes()).hexdigest())
        with patch("scripts.capture_storage.mounted_volume_uuid", return_value="11111111-1111-1111-1111-111111111111"):
            with self.assertRaisesRegex(ValueError, "UUID does not match"):
                capture_root(self.base, self.config)
        self.assertFalse(root.exists())
        self.configure(root, volume_uuid=None)
        with self.assertRaisesRegex(ValueError, "UUID string"):
            capture_root(self.base, self.config)

    def test_volume_probe_refuses_missing_root_and_symlink_without_running_diskutil(self):
        expected = self.base.resolve() / "captures"
        with patch("scripts.capture_storage.subprocess.run") as probe:
            with self.assertRaises(FileNotFoundError):
                mounted_volume_uuid(expected)
            expected.mkdir()
            alias = expected.with_name("alias")
            alias.symlink_to(expected, target_is_directory=True)
            with self.assertRaisesRegex(ValueError, "canonical directory"):
                mounted_volume_uuid(alias)
        probe.assert_not_called()

    def test_diskutil_result_must_identify_exact_backing_mount(self):
        root = self.base.resolve()
        mount = root
        while mount.parent != mount and mount.parent.stat().st_dev == root.stat().st_dev:
            mount = mount.parent
        with patch("scripts.capture_storage.subprocess.run") as probe:
            probe.return_value.stdout = plistlib.dumps({"VolumeUUID": VOLUME_UUID, "MountPoint": str(mount)})
            self.assertEqual(mounted_volume_uuid(root), VOLUME_UUID)
            self.assertEqual(probe.call_args.args[0], ["/usr/sbin/diskutil", "info", "-plist", str(mount)])
            probe.return_value.stdout = plistlib.dumps({"VolumeUUID": VOLUME_UUID, "MountPoint": "/wrong/mount"})
            with self.assertRaisesRegex(ValueError, "identity is unavailable"):
                mounted_volume_uuid(root)

    def test_installed_volume_path_uuid_and_mount_are_all_required(self):
        root = self.base / "captures"
        config_digest = "4" * 64
        signed = {"PhysicalGoCaptureVolumeUUID": VOLUME_UUID,
                  "PhysicalGoCaptureConfigSHA256": config_digest}

        def matches(app):
            return installed_status(root, app, VOLUME_UUID, config_digest)["matches"]

        with patch("scripts.capture_storage.mounted_volume_uuid", return_value=VOLUME_UUID) as probe:
            self.assertTrue(matches(self.make_app(root, **signed)))
            probe.assert_called_once_with(root)
            self.assertFalse(matches(self.make_app(root)))
            self.assertFalse(matches(self.make_app(self.base / "alias", **signed)))
            self.assertFalse(matches(self.make_app(root, PhysicalGoCaptureVolumeUUID=VOLUME_UUID)))
            self.assertFalse(matches(self.make_app(root, **dict(signed, PhysicalGoCaptureConfigSHA256="5" * 64))))
            self.assertFalse(installed_status(root, self.make_app(root, **signed))["matches"])
            self.assertTrue(installed_status(root, self.make_app(root), expected_config_sha256=config_digest)["matches"])
        with patch("scripts.capture_storage.mounted_volume_uuid", return_value="different-volume"):
            self.assertFalse(matches(self.make_app(root, **signed)))

    def test_explicit_build_config_cannot_use_missing_registry_fallback(self):
        with self.assertRaises(FileNotFoundError):
            capture_storage(self.base, self.config, require_config=True)


if __name__ == "__main__":
    unittest.main()
