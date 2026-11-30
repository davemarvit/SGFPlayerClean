# Temporal frame storage experiment

Offline prototypes only. These scripts do not change Physical Go runtime sources,
launch the app, access a camera/controller, or modify original recordings.
Generated media and full reports belong in an explicitly selected artifact folder,
not this source directory. No codec dependency is installed by these scripts.

## Measured result

On 160 saved 1920×1080 RGBA images spanning paused board, hand entry, weak laser
signal and settled dot, FFV1 used **49.8% of the existing PNG bytes**. Lossless RGB
H.264 used 81–82%; simple temporal differences plus zlib used 107–122%. Stronger
standalone PNG compression saved only 12–15% and often required more CPU.

A segmented writer saved 150/150 synthetic-time inputs at 10 fps when pixel
verification was deferred until capture ended. Generated output peaked at 239 MB.
Live verification kept up at 5 fps; at 10 fps it caused explicitly recorded
omissions. Queue limits, final drain, cancellation, slow encoder/disk, context
changes, corrupt hashes and isolated process-crash recovery were exercised.

These are exact **decoded RGBA pixel** results, not reproduction of original PNG
compressed bytes. Original PNG hashes, non-IDAT/color/EXIF chunks and capture
metadata remain distinct. Video FPS is only an index transport; sidecar capture
times, context, order and gaps remain authoritative. Repeated saved frames with new
synthetic timestamps are not additional physical observations.

Detailed measured reports and original receipts:

- [Codec comparison](</Users/Dave/Documents/SGF PLayer/work/temporal-frame-storage-20261130/README.md>)
- [Bounded writer and sustained replay](</Users/Dave/Documents/SGF PLayer/work/temporal-frame-storage-20261130/SustainedPrototype.md>)

## Reproduce

Requirements: existing Python 3, Pillow, NumPy, OpenCV, and FFmpeg with FFV1 and
libx264rgb encoders. Run from this directory. Choose a new absolute output path
outside the tested repository; the source recordings below are read-only inputs.

```sh
experiment_output='/Users/Dave/Documents/SGF PLayer/work/temporal-storage-repeat-20261130'
play_recording='/Users/Dave/Documents/SGF PLayer/work/physical-play-batch-0278-20261129/attended/1796023414681641000/recording-segment-1'
paused_recording='/Users/Dave/SGFPlayerClean-worktrees/o15-native-latest-safety-20261129/PhysicalGo/Captures/Diagnostics/Diagnostic 2026-11-29 23-40-36 93FBBAF7'

nice -n 10 python3 benchmark.py --output "$experiment_output" \
  --play-recording "$play_recording" --paused-recording "$paused_recording" --count 40
nice -n 10 python3 streaming_benchmark.py --output "$experiment_output"
nice -n 10 python3 png_benchmark.py --output "$experiment_output"
python3 alpha_control.py --output "$experiment_output"

nice -n 10 python3 sustained_archive_benchmark.py --output "$experiment_output" \
  --run-name sustained-live --seconds 30
nice -n 10 python3 sustained_archive_benchmark.py --output "$experiment_output" \
  --run-name sustained-deferred --deferred-only --seconds 15
nice -n 10 python3 process_crash_control.py --output "$experiment_output"
nice -n 10 python3 archive_negative_controls.py --output "$experiment_output"
```

`benchmark.py` creates the sample manifests needed by later stages. Recorded
results used `--count 40`; the subsequent scripts require at least 40 frames per
sample. `--keep` retains generated benchmark videos and needs extra space; it is
not needed for normal validation. Archive test directories must be fresh so prior
receipts cannot be overwritten. The deferred test is capped at 15 seconds to keep
its generated output below 300 MB. Reports and small fixtures remain after media
cleanup. The source sample paths can be changed with the explicit CLI options.

`segment_archive.py` defines `SegmentWriter` and `ArchiveReader`. It uses four
queued frames and ten-frame segments, separate input/commit outcomes, partial
sidecars, container and pixel hashes, context boundaries and indexed reads.
`process_crash_control.py` sends SIGKILL only to a new isolated prototype process
group that it creates itself; it never targets the app or driver.

## Limits before production use

- The prototype submission ledger performs synchronous I/O from its isolated
  benchmark producer. Do not connect it directly to MainActor or camera/control
  publication. A live integration needs bounded background journal I/O and gap
  aggregation under failures.
- Outcome maps and the fixed 332 MB benchmark source cache are bounded for these
  experiments, not a production long-duration memory design.
- Commit means a completed container/index was fsynced and finalized. Exact pixel
  readback is a separate event; a quick input pipe write is neither of those.
- Full event journals/assets, compatibility with existing PNG readers, codec
  packaging, real ENOSPC at each write, power-loss/fsync failures and longer app
  load tests remain integration work. A process-crash test is not a power-loss
  guarantee. No live format change or original-archive conversion is authorized
  by these experiments.
- Runs occurred alongside other offline work. Short synthetic-time replay is not
  physical acceptance, a controlled-idle benchmark, or justification to change
  camera/laser freshness gates.
