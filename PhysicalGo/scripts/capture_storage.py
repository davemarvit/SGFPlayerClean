"""Shared capture location and read-only installed-app preflight.

This module never moves, creates, downloads or deletes capture data. The installed
Swift app reads PhysicalGoCaptureDirectory from its signed Info.plist; build.py
uses this resolver to populate that key for future builds.
"""
import argparse
from dataclasses import dataclass
import hashlib
import json
from pathlib import Path
import plistlib
import subprocess
from uuid import UUID


DEFAULT_CONFIG = Path.home() / "Library/Application Support/Physical Go/capture-storage.json"
PHYSICAL_GO_ROOT = Path(__file__).resolve().parents[1]


@dataclass(frozen=True)
class CaptureStorage:
    root: Path
    volume_uuid: str | None = None
    config_sha256: str | None = None


def volume_uuid(value):
    if not isinstance(value, str):
        raise ValueError("Capture volume UUID must be a UUID string")
    return str(UUID(value)).upper()


def mounted_volume_uuid(root):
    """Read the backing volume identity using directory and disk metadata."""
    if root.resolve(strict=True) != root or not root.is_dir():
        raise ValueError(f"Volume-bound capture path must be an existing canonical directory: {root}")
    device = root.stat().st_dev
    mount = root
    while mount.parent != mount and mount.parent.stat().st_dev == device:
        mount = mount.parent
    try:
        result = subprocess.run(
            ["/usr/sbin/diskutil", "info", "-plist", str(mount)],
            check=True, capture_output=True, timeout=10,
        )
        metadata = plistlib.loads(result.stdout)
    except (subprocess.SubprocessError, plistlib.InvalidFileException, OSError) as error:
        raise ValueError(f"Cannot verify the backing capture volume at {mount}") from error
    if (not isinstance(metadata, dict) or metadata.get("MountPoint") != str(mount)
            or root.resolve(strict=True) != root or root.stat().st_dev != device):
        raise ValueError(f"Capture mount changed or its identity is unavailable: {mount}")
    return volume_uuid(metadata.get("VolumeUUID"))


def capture_storage(physical_go_root=PHYSICAL_GO_ROOT, config_path=None, *, require_config=False):
    config_path = Path(config_path) if config_path is not None else DEFAULT_CONFIG
    try:
        content = config_path.read_bytes()
    except FileNotFoundError:
        if require_config or config_path.is_symlink():
            raise
        return CaptureStorage(Path(physical_go_root).resolve() / "Captures")
    config = json.loads(content)
    if not isinstance(config, dict) or config.get("schema_version") != 1:
        raise ValueError(f"Unsupported capture storage configuration: {config_path}")
    value = config.get("active_root")
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"Missing active_root in {config_path}")
    root = Path(value).expanduser()
    if not root.is_absolute() or root == Path(root.anchor):
        raise ValueError(f"active_root must be an absolute capture directory: {config_path}")
    expected = volume_uuid(config["volume_uuid"]) if "volume_uuid" in config else None
    if expected is not None and mounted_volume_uuid(root) != expected:
        raise ValueError(f"Configured capture volume UUID does not match the mounted volume: {root}")
    return CaptureStorage(root, expected, hashlib.sha256(content).hexdigest())


def capture_root(physical_go_root=PHYSICAL_GO_ROOT, config_path=None):
    return capture_storage(physical_go_root, config_path).root


def installed_status(root, app, expected_volume_uuid=None, expected_config_sha256=None):
    """Inspect only Info.plist and directory metadata, never capture contents."""
    info = Path(app) / "Contents/Info.plist"
    if not info.is_file():
        return {"matches": False, "error": f"Installed Info.plist not found: {info}"}
    with info.open("rb") as stream:
        data = plistlib.load(stream)
    value = data.get("PhysicalGoCaptureDirectory")
    if not isinstance(value, str) or not value or not Path(value).is_absolute():
        return {"matches": False, "error": "Installed app has no absolute PhysicalGoCaptureDirectory"}
    installed_root = Path(value)
    installed_uuid = data.get("PhysicalGoCaptureVolumeUUID")
    if expected_volume_uuid is None:
        matches = installed_uuid is None and installed_root.resolve() == Path(root).resolve()
    else:
        # Keep the signed path spelling exact for a volume-bound installation.
        matches = (value == str(root) and installed_uuid == expected_volume_uuid
                   and expected_config_sha256 is not None
                   and data.get("PhysicalGoCaptureConfigSHA256") == expected_config_sha256
                   and mounted_volume_uuid(Path(root)) == expected_volume_uuid)
    return {
        "version": data.get("CFBundleShortVersionString"),
        "build": data.get("CFBundleVersion"),
        "capture_root": str(installed_root),
        "capture_root_exists": installed_root.is_dir(),
        "capture_volume_uuid": installed_uuid,
        "capture_config_sha256": data.get("PhysicalGoCaptureConfigSHA256"),
        "matches": matches,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=DEFAULT_CONFIG)
    parser.add_argument("--physical-go-root", type=Path, default=PHYSICAL_GO_ROOT)
    parser.add_argument("--root", action="store_true", help="Print only the active captures path")
    parser.add_argument("--check-installed", action="store_true",
                        help="Exit 2 unless the installed app matches the configured path and volume identity")
    parser.add_argument("--installed-app", type=Path, default=Path.home() / "Applications/Physical Go.app")
    args = parser.parse_args()
    if args.root and args.check_installed:
        parser.error("Choose --root or --check-installed")
    try:
        storage = capture_storage(args.physical_go_root, args.config)
        root = storage.root
        if args.root:
            print(root)
            return 0
        report = {
            "config": str(args.config),
            "config_exists": args.config.is_file(),
            "active_root": str(root),
            "active_root_exists": root.is_dir(),
            "volume_uuid": storage.volume_uuid,
            "config_sha256": storage.config_sha256,
            "capture_data_modified": False,
        }
        if args.check_installed:
            report["installed_app"] = installed_status(root, args.installed_app,
                                                       storage.volume_uuid, storage.config_sha256)
        print(json.dumps(report, indent=2))
        if args.check_installed and (not root.is_dir() or not report["installed_app"]["matches"]):
            return 2
        return 0
    except (OSError, ValueError, plistlib.InvalidFileException) as error:
        parser.exit(2, f"Capture storage check failed: {error}\n")


if __name__ == "__main__":
    raise SystemExit(main())
