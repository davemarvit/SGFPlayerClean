# Wooden board perimeter profile

The physical wood edge is stored independently from `BoardCalibration` in
`~/Library/Application Support/Physical Go/wooden-board-perimeter.json`.
Legacy installations keep their existing printed-grid encoding and camera context.
A native full reset creates a separate setup with its own measured perimeter.
Use the setup controls to review and save the four corners of the top wooden
surface in the magnified camera view. Numbered marks and the next corner
appear beside the preview. Use **Reset marks** to pick the corners again on
the frozen frame.

```json
{
  "schemaVersion": 1,
  "cameraID": "camera unique ID",
  "referenceCalibrationSHA256": "64 lowercase hex characters",
  "referenceImageSHA256": "64 lowercase hex characters",
  "imageWidth": 1920,
  "imageHeight": 1080,
  "boundary": {
    "size": 19,
    "vertices": [
      {"x": -0.6, "y": -0.6},
      {"x": 18.6, "y": -0.6},
      {"x": 18.6, "y": 18.6},
      {"x": -0.6, "y": 18.6}
    ]
  }
}
```

Those example vertices are illustrative, not a measurement for any real board.
Measure TL/TR/BR/BL at the edge of the top wooden surface in an independently
aligned camera frame, then project through that frame's grid transform into
canonical grid coordinates. `referenceImageSHA256` records the measured camera
image's provenance; it need not be the app's empty-board reference image.
`referenceCalibrationSHA256` is the SHA256 of the sorted-key JSONEncoder encoding
of the app's reference grid. The exact bytes are already available by base64
decoding the grid payload after the first slash in `cameraContext`. After a full
reset it ends before the period and setup UUID. The matching `setupGeneration`
field is required in the current profile. Existing profiles have no UUID.

The store reads the bounded profile once during `ExperimentModel` initialization.
Camera processing receives an immutable snapshot; no file reads occur on the
analysis path. A snapshot requires matching camera ID, reference-grid digest,
image dimensions and a valid convex polygon enclosing the outer grid within the
existing two-cell sampling margin. Current independently tracked grid geometry
projects the canonical wood boundary into each image. A present invalid or
mismatched profile produces an unknown hand verdict and an explanatory camera
notice. It does not silently become a clear view. An absent profile preserves
the existing legacy boundary behavior only when no profile has been configured.
A successful load sets the persistent `PhysicalGo.woodenBoardPerimeterRequired`
setting; later absence fails unknown. The in-app measurement activates the
current setup's profile after the camera image and measurement record save
together. The next live frames still verify alignment and hand clearance.
Laser commissioning follows independently.

`HandOutlineSampling` partitions each actual 3×3 image footprint at the measured
wood edge. Interior-centered samples consume only interior pixels; exterior
samples are retained only as connectivity context and consume only exterior
pixels. A four-edge distance bound identifies wholly contained footprints; only
boundary patches require per-pixel clipping. Fewer than four usable samples
produce unknown color. The companion tracker requires independent raw interior
foreground evidence before outside connectivity can seed an entry.

`HandOutlineSampling` passes the profile boundary to the outline tracker; pose
fallback uses the same boundary. Pose coordinates are measured with the same
current grid calibration used for outline sampling. The perimeter is not evidence
of hand clearance, stone occupancy, board alignment or a completed move.

## Reset and verification

**Recalibrate and continue current game** keeps the paused game and its stones.
Find the printed grid in the current live view and measure the wood outline on
that view. Resume rechecks the saved position. The old empty reference is
retained as evidence and has no authority for this setup.

**New game with a new setup** archives the current game. After the printed
grid and wood outline are verified, the app automatically captures a reference
from a series of empty, hand-clear frames. **New game with the same setup**
archives the game and refreshes the empty reference after the same checks.
The refreshed image uses the grid measured in that frame and retains the
existing laser and perimeter binding.

Each new setup starts with an unknown hand verdict until its own outline and
fresh clearance qualify. Its setup UUID is shared by the camera binding and
perimeter profile. The measurement bundle under the configured capture root
contains the original camera frame as PNG, the picked corners and the exact
SHA-256. Previous camera evidence stays at its original path. Recommission the
laser for the new setup. The outline gives the host its measured boundary and
does not supply an optical anchor or movement authority.

## Verification

The final optimized `--wood-perimeter-test` suite passed 110,651 assertions
(most are exact per-pixel comparisons), including
profile roundtrip and required-profile activation/deletion; missing, malformed, oversized, wrong-camera, wrong-resolution
and wrong-reference files; crossed polygons; immutable loaded snapshots; unchanged
grid encoding; and unknown early/full pipeline verdicts for invalid configuration.
The actual image tests change every pixel outside the wooden surface to black,
white or red while holding the interior fixed: every interior hand sample remains
identical and the hand verdict stays clear. A 0.15-cell-deep fingertip crossing
the top wooden edge stops clearance even when the supplied pose detects no hand.
The retained 1920×1080 camera image also passes the complete native camera-analysis
path with `checkAlignment:true` and its saved tracking anchor after all exterior
pixels become black, white or red; both grid alignment and hand clearance remain
valid. A valid trapezoid whose extrapolated sampling area crosses a projective
horizon cannot trap an integer conversion; unavailable wood projections produce
unknown hand evidence.
An optional `PHYSICAL_GO_MEASURED_PERIMETER` path adds validation against the
adjacent retained `wood-boundary-camera/frame.json` and `frame.png` artifacts.
The November 25 measured profile passed the actual Swift loader, reference-grid
digest, camera/dimensions and source-image digest checks.

These tests used the companion `HandBoardBoundary`, `HandMotionTiming` and
`HandOutlineTracker` implementation from companion commit `ffef7ed`. Root owns
combined native regression/build validation, package installation and attended
edge/corner/outside-motion checks. No hardware, live app or calibration was
modified by this source work.

On the retained 1920×1080 frame, optimized seven-sample measurements were:

| Work | Legacy median / maximum | Measured perimeter median / maximum |
| --- | --- | --- |
| Hand outline sampling | 3.069 / 3.195 ms | 3.333 / 8.216 ms |
| Early camera safety | 60.582 / 100.471 ms | 61.022 / 67.037 ms |

Seven repetitions are too few to characterize tail latency. The early-safety benchmark uses the retained real frame with local appearance
recognition and a fixed grid, without an empty reference or live registration.
It is a differential offline workload measurement, not current end-to-end game
latency or proof that every live observation satisfies the 600 ms limit.
