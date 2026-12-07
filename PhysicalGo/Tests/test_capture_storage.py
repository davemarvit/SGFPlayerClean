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
DATA_UUID = "989FC1DD-7626-4264-AA8B-9EC6A3AEFBC9"
DF_HEADER = "Filesystem   1024-blocks     Used Available Capacity Mounted on"


def df_output(mount, device="/dev/disk3s5"):
    return subprocess.CompletedProcess([], 0, f"{DF_HEADER}\n{device} 100 50 50 50% {mount}\n")


def disk_output(mount, device="/dev/disk3s5", identifier=None, uuid=VOLUME_UUID):
    return subprocess.CompletedProcess([], 0, plistlib.dumps({
        "MountPoint": str(mount), "DeviceNode": device, "DeviceIdentifier": identifier or Path(device).name,
        "VolumeUUID": uuid,
    }))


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

    def test_apfs_firmlink_uses_the_backing_device_instead_of_the_path_ancestors(self):
        root = self.base.resolve() / "Users/Dave/ActiveCaptures"
        mount = self.base.resolve() / "System/Volumes/Data"
        root.mkdir(parents=True)
        mount.mkdir(parents=True)
        self.assertFalse(root.is_relative_to(mount))
        self.assertEqual(root.stat().st_dev, root.parent.stat().st_dev)
        self.assertEqual(root.stat().st_dev, mount.stat().st_dev)
        with patch("scripts.capture_storage.subprocess.run",
                   side_effect=[df_output(mount), disk_output(mount, uuid=DATA_UUID), df_output(mount)]) as probe:
            self.assertEqual(mounted_volume_uuid(root), DATA_UUID)
        self.assertEqual([call.args[0] for call in probe.call_args_list], [
            ["/bin/df", "-kP", str(root)], ["/usr/sbin/diskutil", "info", "-plist", "/dev/disk3s5"],
            ["/bin/df", "-kP", str(root)],
        ])
        self.assertTrue(all(call.kwargs["check"] and call.kwargs["timeout"] > 0 for call in probe.call_args_list))

    def test_external_volume_uses_exact_mount_even_with_spaces(self):
        mount = self.base.resolve() / "T9 Archive"
        root = mount / "PhysicalGo/Captures"
        root.mkdir(parents=True)
        device = "/dev/disk14s2"
        with patch("scripts.capture_storage.subprocess.run", side_effect=[
            df_output(mount, device), disk_output(mount, device), df_output(mount, device),
        ]):
            self.assertEqual(mounted_volume_uuid(root), VOLUME_UUID)

    def test_diskutil_result_must_identify_exact_backing_device_and_mount(self):
        root = self.base.resolve()
        for metadata in (disk_output("/wrong/mount"), disk_output(root, "/dev/disk3s1s1"),
                         disk_output(root, identifier="disk9s3"), subprocess.CompletedProcess([], 0, b"broken"),
                         subprocess.CompletedProcess([], 0, b"<?xml version='1.0'?><plist><dict>")):
            with self.subTest(metadata=metadata), patch(
                "scripts.capture_storage.subprocess.run", side_effect=[df_output(root), metadata],
            ):
                with self.assertRaisesRegex(ValueError, "backing capture"):
                    mounted_volume_uuid(root)

    def test_wrong_configured_uuid_is_refused_on_verified_backing_device(self):
        root = self.base.resolve()
        self.configure(root, volume_uuid=VOLUME_UUID)
        with patch("scripts.capture_storage.subprocess.run",
                   side_effect=[df_output(root), disk_output(root, uuid=DATA_UUID), df_output(root)]):
            with self.assertRaisesRegex(ValueError, "UUID does not match"):
                capture_root(root, self.config)

    def test_volume_or_capture_directory_replacement_during_verification_is_refused(self):
        mount = self.base.resolve()
        root = mount / "captures"
        root.mkdir()
        for new_mount in (df_output(mount, "/dev/disk9s3"), df_output("/another/mount")):
            with self.subTest(new_mount=new_mount), patch("scripts.capture_storage.subprocess.run", side_effect=[
                df_output(mount), disk_output(mount), new_mount,
            ]):
                with self.assertRaisesRegex(ValueError, "mount changed"):
                    mounted_volume_uuid(root)

        def replace_directory(command, **kwargs):
            if command[0] == "/usr/sbin/diskutil":
                root.rename(mount / "original")
                root.mkdir()
                return disk_output(mount)
            return df_output(mount)

        with patch("scripts.capture_storage.subprocess.run", side_effect=replace_directory):
            with self.assertRaisesRegex(ValueError, "mount changed"):
                mounted_volume_uuid(root)

    def test_unavailable_or_malformed_backing_probe_fails_closed(self):
        root = self.base.resolve()
        for output in ("", f"{DF_HEADER}\nserver:/mount 100 50 50 50% {root}\n",
                       f"{DF_HEADER}\n/dev/disk3 100 50 50 50% relative\n",
                       f"{DF_HEADER}\n/dev/disk3 100 50 50 50% {root}\n/dev/disk4 100 50 50 50% {root}\n"):
            with self.subTest(output=output), patch("scripts.capture_storage.subprocess.run", return_value=
                subprocess.CompletedProcess([], 0, output)
            ) as probe:
                with self.assertRaisesRegex(ValueError, "backing capture mount"):
                    mounted_volume_uuid(root)
                probe.assert_called_once()
        for side_effect in (subprocess.TimeoutExpired("/bin/df", 5),
                            [df_output(root), subprocess.CalledProcessError(1, "/usr/sbin/diskutil")]):
            with self.subTest(side_effect=side_effect), patch(
                "scripts.capture_storage.subprocess.run", side_effect=side_effect,
            ):
                with self.assertRaisesRegex(ValueError, "Cannot verify"):
                    mounted_volume_uuid(root)

    def test_backing_mount_cannot_be_an_existing_symlink(self):
        root = self.base.resolve()
        mount = root / "mount"
        mount.symlink_to(root, target_is_directory=True)
        with patch("scripts.capture_storage.subprocess.run", return_value=df_output(mount)) as probe:
            with self.assertRaisesRegex(ValueError, "canonical directory"):
                mounted_volume_uuid(root)
        probe.assert_called_once()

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
