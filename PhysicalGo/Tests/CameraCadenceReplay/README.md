# Recorded camera comparison

These offline tests never launch the app or use a live camera. The recorder experiment knows the archived board signatures. The imaging experiments have different inputs. A successful replay does not establish that a future view can safely be skipped.

Run these suites from the isolated PhysicalGo directory. The optional sustained run uses real callback timing and repeated fixture pixels. Its hand pose is injected as clear. It needs a quiet machine. The shorter tests exercise the same deadlines with a controlled clock in the scheduler.

```sh
python3 -B build.py --camera-recorded-demand-test
python3 -B build.py --camera-audit-schedule-test
PG_AUDIT_SUSTAINED=1 python3 -B build.py --camera-audit-pair-test
python3 -B build.py --camera-raw-cache-test
```

## Local evidence

Read the current CaptureStorage contract and verify T9 first. The replay scripts use historical paths in the December 19 workspace. Run copies in an unused directory on the verified work volume alongside the camera-cadence359 and white172 worktrees. This preserves the source manifest and keeps binary output off the internal disk. The full stream comparison expects the original six sequences. A changed corpus needs its own manifest and counts. Avoid overwriting a former run.

```sh
set -eu
board=$(pwd -P)
volume=$(dirname "$(dirname "$board")")
original="$volume/white172/native359-source/PhysicalGo"
captures=$(python3 -B /Users/Dave/SGFPlayerClean/PhysicalGo/scripts/capture_storage.py --root)
scratch=$(mktemp -d "$volume/recorded.XXXXXXXX")
export TMPDIR="$scratch/"
cp -R Tests/CameraCadenceReplay/. "$scratch/"
cd "$scratch/paired-camera"
bash run.sh "$original" "$board" base
bash run.sh "$board" "$board" candidate "$captures"/ObservedPlay/*/rim-*
python3 -B check.py "$board" result.json
cd "$scratch/heldout"
xcrun swiftc -O -module-cache-path ./swift-module-cache "$board/Sources/CameraTileDifference.swift" main.swift -o tile-compare
python3 -B replay.py > results.txt
python3 -B spread.py > spread.log
python3 -B transfer.py "$board" > transfer.log
cd "$scratch/clock-replay"
python3 -B replay.py > result.json
```

The clock replay joins recorded timestamps. It cannot certify current safety or prove load savings. The native detector comparison runs both versions on the same reviewed images, then scores additional archived sequences against one anchor per stream. The [initial image comparison](heldout/Method.md) uses a Pillow grayscale proxy for the native tile operation. The spatial follow-up is exploratory and needs NumPy and Pillow. It tests one patch per crossing, a shared intensity offset and approximate translation from nine regions. A translation estimate or low residual alone is insufficient for recalibration, hand clearance, move acceptance or suppression of a reading. The scripts write measurements only.
