#!/bin/bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
cd "$here"
root="$1"; candidate="$2"; mode=$3; shift 3
xcrun swiftc -O -whole-module-optimization -swift-version 5 -D PHYSICAL_GO -target arm64-apple-macosx14.0 "$root"/../SGFPlayerClean/Models/{OGSModels,OGSScoringState}.swift "$root"/Sources/{BoardVision,StoneGeometry,BoardAppearanceDetector,LightingCompensation,HandMotionTiming,HandBoardBoundary}.swift "$candidate"/Sources/CameraTileDifference.swift RecordedAudit.swift -o "$mode"
./"$mode" "$candidate"/Tests/Fixtures/ShadowRegression/v1 "$@" > "$mode".txt
