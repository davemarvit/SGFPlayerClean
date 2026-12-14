# Why the F6 dot disappeared

**December 13, 2026 · Offline analysis of the attended F6 retry.** The four combined positions were at most 1.11 camera pixels apart. During the final five-frame measurement the detector chose patches as much as 12.47 pixels apart. The camera mapping and both reported motor positions stayed the same. These observations do not establish that the physical beam moved 12.47 pixels.

![F6 camera measurements on matching axes. The four combined centers are tightly grouped. Frames 232 and 235 fall just outside the shaded 0.30-cell boundary.](F6PixelEvidence.png)

## What the limit measured

One cell is the spacing between neighboring intersections. At F6, adjacent grid steps projected to about 46 and 38 camera pixels in the two directions. The circle of radius 0.30 cells therefore looks like an ellipse. **0.30 is distance from F6, not allowed motion between readings.** It leaves margin before the halfway point to a neighboring intersection. It is a placement tolerance chosen in the software. There is no physical discontinuity at 0.30.

The camera reported overlap with a stone near a vacant target. In this case the installed host can still indicate F6 if the combined center and every retained patch center are within tolerance across the relevant camera mappings. Three batches satisfied that test. The fourth failed. The alternative check for exposed wood also did not qualify the dot, so the host ended the indication 1.71 seconds after readiness. The click had already played.

## What the detector selected

The detector compares the lit image with the unlit board, groups connected pixels that pass its red-signal thresholds and tracks a candidate across frames. A representative image formed from the five frames supplies a separate brightness-weighted center. The patch tracker can pick different parts of the light pattern. Its eight-pixel search distance is measured from a common candidate. Two selected patches can therefore be more than eight pixels apart.

| Camera frame | Selected center in pixels | Selected area in pixels | Distance to F6 in cells |
|---|---:|---:|---:|
| 232 | 682.42, 317.29 | 55 | **0.357** |
| 233 | 694.17, 313.97 | 63 | 0.209 |
| 234 | 694.23, 313.27 | 71 | 0.191 |
| 235 | 683.34, 315.69 | 61 | **0.316** |
| 237 | 689.26, 314.47 | 103 | 0.228 |

Frame 232 contained a 55-pixel left patch and a 39-pixel right patch. In frame 233 the right patch was larger at 63 pixels and the left had 29. In frame 235 the right side split into patches of 37 and 26 pixels. The 61-pixel left patch won. In frame 237 the detector reported a single 103-pixel patch. This explains the apparent jump in the chosen center. The retained data cannot isolate the physical cause of the changing shape.

The combined distances across batches ending at frames 199, 215, 228 and 237 were 0.191, 0.187, 0.199 and 0.202 cells. All 20 selected patch centers indicated F6 as the nearest grid point. Rejecting the last batch as uncertain does not by itself justify interrupting the game.

## Proposed test

At an already confirmed stationary point, compare the combined center with the earlier confirmed position. If individual patch centers disagree, try a short fresh observation before ending the hold. Test the same rule on a real shift toward a neighbor, two independent reflections, an entering hand and an already placed stone. Do not turn a doubtful reading into a new placement cue or a calibration update. No runtime behavior changed in this analysis.

## Evidence

This reconstruction used the saved candidate lists and the installed selector and coordinate mapping for host b48803d. The individual distance column uses the fixed grid. The dark and lit mappings independently put the same two readings outside the limit. The reconstruction does not rerun segmentation from five original images. Their individual raw images were not all available in the failure record.

- [Recorded trial and closure](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/white56-3/Result.md>) and [camera mappings](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/f6-retry-1/centers.txt>)
- [Pixel measurements and candidate lists](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/attended/f6-retry-1/pixel-audit.json>) and [reconstruction](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/execution/white56/qualification/f6_pixel_audit.py>)
- [Candidate extraction and weighting](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/point_vision.py>) · [Selection](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/spot_clusters.py>) · [Qualification](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/feedback_stone_acquisition.py>) · [Hold failure](</Users/Dave/Documents/SGF PLayer/work/observed-play-20261211/host/Firmware/bridge_feedback.py>)
