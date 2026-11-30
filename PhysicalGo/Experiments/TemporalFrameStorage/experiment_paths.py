"""Explicit artifact paths shared by these standalone offline experiment scripts."""
import argparse
import os
from pathlib import Path
import sys

parser = argparse.ArgumentParser(
    description="Offline temporal-frame storage experiment; never edits source recordings.",
    epilog="benchmark.py also accepts --count N and --keep. See README.md for each stage.")
parser.add_argument("--output", type=Path,
                    default=os.environ.get("PHYSICAL_GO_STORAGE_EXPERIMENT_OUTPUT"),
                    help="Absolute artifact directory outside this experiment source directory (required).")
parser.add_argument("--play-recording", type=Path,
                    default=os.environ.get("PHYSICAL_GO_STORAGE_PLAY_RECORDING",
                        "/Users/Dave/Documents/SGF PLayer/work/physical-play-batch-0278-20261129/attended/1796023414681641000/recording-segment-1"))
parser.add_argument("--paused-recording", type=Path,
                    default=os.environ.get("PHYSICAL_GO_STORAGE_PAUSED_RECORDING",
                        "/Users/Dave/SGFPlayerClean-worktrees/o15-native-latest-safety-20261129/PhysicalGo/Captures/Diagnostics/Diagnostic 2026-11-29 23-40-36 93FBBAF7"))
args, remaining = parser.parse_known_args()
if args.output is None:
    parser.error("--output is required; generated media and full reports must stay outside the source directory")
if not args.output.is_absolute():
    parser.error("--output must be absolute")
ROOT = args.output.resolve()
if ROOT.is_relative_to(Path(__file__).resolve().parent):
    parser.error("--output must be outside this experiment source directory")
PLAY = args.play_recording.expanduser().resolve()
PAUSED = args.paused_recording.expanduser().resolve()
ROOT.mkdir(parents=True, exist_ok=True)
# The isolated crash-test subprocess inherits the same explicitly selected paths.
os.environ["PHYSICAL_GO_STORAGE_EXPERIMENT_OUTPUT"] = str(ROOT)
os.environ["PHYSICAL_GO_STORAGE_PLAY_RECORDING"] = str(PLAY)
os.environ["PHYSICAL_GO_STORAGE_PAUSED_RECORDING"] = str(PAUSED)
# Leave each script's own options/positional arguments for its existing parser.
sys.argv = [sys.argv[0], *remaining]
