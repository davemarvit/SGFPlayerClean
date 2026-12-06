# Startup endpoint and evidence lifecycle

Qualified source4f336c7: endpoint758ebe5/lifecyclef5d39ec. Package/result branch `codex/pgw03-startup-package-20261206`, result07a4479; no production changes after source qualification. Read the canonical roadmap/checklist for installation and physical status; this page explains entry points only.

- `Firmware/bridge_endpoint.py` owns exact account-derived native endpoint bytes. `Tools/launch_reviewed_feedback.py` verifies them even offline; successor installation command construction uses `launcher_bridge_options()`. Socket peers still authenticate exact paths and ownership.
- `bridge_preparation.gameplay_snapshot` returns private original-time evidence and a source-aware `FrameReader`. `_new_gameplay` registers these facts in `GameplayEvidence` live/mirror candidates before installing the current admission.
- `FrameReader` preserves both independently validated candidates if live arrives during cold mirror acquisition. `GameplayEvidence` arbitrates with monotonic evaluation clocks, original candidate clocks and identity high-water checks. Schema1 compatibility may upgrade once; late legacy data cannot regain authority.
- `GameplayHardware.refresh_gameplay_mirror_once` acquires outside the command gate and commits optionally under a nonblocking current-generation fence. `gameplay_guard` checks live version even when optional-source retirement left no selection, then performs bounded live-only revalidation.
- `test_startup_evidence_lifecycle.py`, `test_startup_composed_workflow.py` and `test_native_startup_composed.py` exercise cold construction through recovery/shutdown with explicit synthetic device/optical boundaries. Tests are not installation or physical evidence.

[qualified result](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/4f336c7/validation/startup-qualified-result.md); [contract](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/4f336c7/validation/pgw03-startup-contract.md).

Package entry point: reviewed `stage_startup.py` (adapter816fbd0), with compact receipt/logs/reviews in `validation/startup-package/`; [package result](https://github.com/davemarvit/DYNAMIXEL-Go-Pointer/blob/07a44798d1bd19b13b6be8e8b5af82f393cbdf1f/validation/startup-package/result.md). The generated workspace package already exists. Historical `stage.py` and old installer/game pins are obsolete. Successor installation preparation must consume exact account-derived `launcher_bridge_options()` and current package/preservation pins; no installation or device access is included in package qualification.
