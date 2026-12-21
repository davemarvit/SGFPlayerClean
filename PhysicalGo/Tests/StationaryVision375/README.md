# 375 stationary registration experiment

This is a test executable only. It links the existing optimized 374 runtime and requires the registered local N11 fixtures on Dave's Mac. It has no camera session, controller connection, app launcher or output authority. Keep all generated data on verified T9. Follow AGENTS.md including the capture contract and root check before running any test.

The entry point is Measure.swift. Run from this folder using a new alphanumeric build tag and fresh run directories. The build helper pins the shared inputs and generates Fixture.swift from the 374 test fixture and context initializer. The other generated file, DirectSampling.swift, is included for review. Its generator adapts the original sampling coordinates, boundary clipping and edge algorithms to read BGRA directly.

```sh
python3 -B run.py build trial06
python3 -B run.py run trial06 geometry06 matrix 0
python3 -B run.py run trial06 controls06 controls 0
python3 -B run.py run trial06 full06 audit 0
python3 -B run.py run trial06 warp06 warp 65
python3 -B run.py run trial06 rim06 rim 65
python3 -B run.py run trial06 old06 old 65
python3 -B summary.py geometry06
python3 -B report.py controls06 warp06 rim06 old06
```

The baseline used 16 samples per tile in f6d45d4, then 64 for the denser experiment. The audit routes the challenge to the production recognition worker synchronously after the measured decision. It supplies the observational shadow with the same frame key, no converted direct image and the observed safety fields. Its paired flag reports a matching state and key. Consult the audit result separately. The timed holds omit recognition work. They measure component cost, not live-camera or host coverage.

No test result here justifies dropping the hand outline, treating a missing pose as clear or replacing a real camera timestamp. Never reset the light deadline from registration or a comparison.
