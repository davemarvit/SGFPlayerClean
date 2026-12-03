"""Shared capture location and read-only installed-app preflight.

This module never moves, creates, downloads or deletes capture data. The installed
Swift app reads PhysicalGoCaptureDirectory from its signed Info.plist; build.py
uses this resolver to populate that key for future builds.
"""
import argparse
import json
from pathlib import Path
import plistlib


DEFAULT_CONFIG = Path.home() / "Library/Application Support/Physical Go/capture-storage.json"
PHYSICAL_GO_ROOT = Path(__file__).resolve().parents[1]


def capture_root(physical_go_root=PHYSICAL_GO_ROOT, config_path=None):
    config_path = Path(config_path) if config_path is not None else DEFAULT_CONFIG
    if not config_path.exists():
        return Path(physical_go_root).resolve() / "Captures"
    config = json.loads(config_path.read_text())
    if not isinstance(config, dict) or config.get("schema_version") != 1:
        raise ValueError(f"Unsupported capture storage configuration: {config_path}")
    value = config.get("active_root")
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"Missing active_root in {config_path}")
    root = Path(value).expanduser()
    if not root.is_absolute() or root == Path(root.anchor):
        raise ValueError(f"active_root must be an absolute capture directory: {config_path}")
    return root


def installed_status(root, app):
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
    return {
        "version": data.get("CFBundleShortVersionString"),
        "build": data.get("CFBundleVersion"),
        "capture_root": str(installed_root),
        "capture_root_exists": installed_root.is_dir(),
        "matches": installed_root.resolve() == Path(root).resolve(),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=DEFAULT_CONFIG)
    parser.add_argument("--physical-go-root", type=Path, default=PHYSICAL_GO_ROOT)
    parser.add_argument("--root", action="store_true", help="Print only the active captures path")
    parser.add_argument("--check-installed", action="store_true", help="Exit 2 if the installed app uses another path")
    parser.add_argument("--installed-app", type=Path, default=Path.home() / "Applications/Physical Go.app")
    args = parser.parse_args()
    if args.root and args.check_installed:
        parser.error("Choose --root or --check-installed")
    try:
        root = capture_root(args.physical_go_root, args.config)
        if args.root:
            print(root)
            return 0
        report = {
            "config": str(args.config),
            "config_exists": args.config.is_file(),
            "active_root": str(root),
            "active_root_exists": root.is_dir(),
            "capture_data_modified": False,
        }
        if args.check_installed:
            report["installed_app"] = installed_status(root, args.installed_app)
        print(json.dumps(report, indent=2))
        if args.check_installed and (not root.is_dir() or not report["installed_app"]["matches"]):
            return 2
        return 0
    except (OSError, ValueError, plistlib.InvalidFileException) as error:
        parser.exit(2, f"Capture storage check failed: {error}\n")


if __name__ == "__main__":
    raise SystemExit(main())
