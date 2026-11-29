# O16 confirmation: mixed white-body windows and accepted-state evidence

## Delivered scope

Production source `82e2342` + `270f154`, test correction `8ae4a36`, branch
`codex/pg23-o16-neighbor-attribution`, based on installed
`26164e418345557da804603db1de803d70bc9ebd`. The narrow change is in BoardVision;
StoneFootprint gains Equatable for exact receipt dependencies. PhysicalAI's
transition policy, game state, clocks, calibration and laser safety are unchanged.

No hardware, camera acquisition, app operation or installation was performed.
Physical acceptance remains open. Root owns the separate broader accepted-state
transition implementation; this report does not claim that policy is part of
these commits.

## Exact observed cause

Recording retained intact:
`/Users/Dave/SGFPlayerClean-worktrees/requirements-integration-20261126/PhysicalGo/Captures/Diagnostics/Diagnostic 2026-11-28 23-26-04 1B5125FE`.

Root evidence directory:
`/Users/Dave/Documents/SGF PLayer/work/timing-repair-20261128/attended/1795937053522989000`.

Last recorded frame1862, capture uptime2196108.614767167, reproduces all361 raw
readings with the immutable installed runtime. White O16 is canonical98, with
confidence1 and outline quality .99730. The unresolved neighbor is canonical78,
displayed P17, confidence .625. All246 retained `ambiguous_new_stone` trace events
name98 blocked only by78. Weak EMPTY99 already has fresh positive support when
needed. The immutable detector returns **coveredGridPoints=[]**, including78;
there is no positive covered-grid contradiction at P17.

Two independent recognition paths explain the stall:

1. `excludesAdditionalStone` finds six dark samples at column2.48,
   rows3.52–3.92, along existing Black79/P16's left edge. Their intensity is
   .156–.494 against reference .741–.767. Black79 is strongly labeled but its
   outline quality .704 is rejected; it cannot provide an admitted body mask.
   The existing unexplained-color veto rejects these samples. This veto and its
   thresholds remain unchanged.
2. The alternative positive wood/cross detector also fails: a fixed sampling
   window partly includes the strong White97/O17 body below P17. Ordinary
   unmasked support is16/24 wood samples. Existing reference-backed cleanup
   accounts for black neighbors, not this white-body contamination.

The patch repairs the second path. It does not reinterpret the dark Black79
pixels as wood or promote Black79's rejected outline.

## Current-pixel proof

White97 has a current, independently located outline. Six sampled3×3 windows
near its edge contain respectively1,3,9,9,8 and2 actual bright pixels inside
that outline. A window mean may therefore look neither fully white nor like
unchanged wood. Testing the entire window as pure white was a failed diagnostic
hypothesis, not a requirement added to the classifier.

The producer now excludes such contaminated windows only when:

- The current White reading and outline strongly and uniquely locate its own
  intersection. The existing inset or stronger clearly-nearest criteria apply,
  with an outside margin from other crossings. No intended AI point or saved
  game label supplies this geometry.
- An actual constituent pixel lies inside that current body and exceeds its
  corresponding empty-reference pixel by the existing .12 bright-white amount.
  Merely predicting a footprint or observing a dark/shaded pixel is insufficient.
- At least16 independently sampled wood patches remain, at least75% match, and
  both unmasked printed rails independently retain at least75% agreement.
  White masking does not enable the separate shaded-wood fallback.

On1862, this leaves15/19 matching wood samples, horizontal rail4/4 and vertical
rail3/4. Scalar confidence stays .75. The existing typed fresh-empty receipt now
also binds the contributing White97 reading and exact shape, with its six
contaminated-window count. Reading/shape removal or replacement, manual edits,
tracker reassignment, time, image or reference changes invalidate that receipt.
It has no hand-clearance, darkness, laser, target or temporal-confirmation power.

Only point78 changes in the exact frame. The body contributor is97, not new target98.

## Validation and limits

- **66 pixel-replay checks passed:** fourteen distinct retained frames1848–1862
  (1850 has no analysis event), plus ten synthetic opaque/partial Black, White,
  neutral/wood-colored, occlusion and horizontal/vertical halfway controls.
  All ten controls withhold P17 empty proof.
- Thirteen recorded frames gain proof. Frame1857 retains its original uncertainty
  when a smaller fitted body cannot explain enough pixels. This legitimate
  abstention was preserved rather than weakening support to force every frame.
- **826 real-controller checks passed:** the recorded White sequence and an
  explicitly synthetic Black turn/color variant confirm after
  **0.519966749 seconds of original capture-time span**. Original readings,
  missing/invalidated receipts, stale/foreign evidence, hand and actual
  unexpected-extra controls remain blocked under the26164e4 controller policy.
  A single legal human reply alongside a pending AI placement remains accepted;
  unexpected-extra controls use two extra stones, not that legitimate reply.
- **253 provenance/schema checks**, **113 existing controller/pipeline checks**
  and **69 existing ambiguous-placement checks** passed.

This is an offline counterfactual on retained images with isolated test clocks
and reconstructed controller state, not an exact original controller checkpoint
or a physically measured speedup. The Black case tests consumer symmetry, not a
second real camera placement. The opaque synthetic controls are not exhaustive
coverage of every stone, reflection, hand or occlusion shape.

The broader accepted-prior policy may legitimately confirm an unchanged weak
neighbor even when this fresh pixel receipt is absent. Combined integration
must distinguish that independent route from restoring an invalid receipt.
Actual competing objects, ambiguous placements and source/safety guards remain
separate requirements.

Tested runtime:
`51221ac39c951a2e2c72a70704640b17dbf2ea6acb85c008f585ecf6478f1eaa`
(178 source inputs,361 artifacts). Successful new controller runner:
`e779274915215b437d67910610c6a0aa1ee715cc3f48f9806fdc2cf41121f645`.

Portable fixture and original image/source pins are in
`Tests/Fixtures/O16WhiteNeighbor`. Reproduction flags are
`--ai-white-neighbor-evidence-test`, `--ai-empty-evidence-test`,
`--ai-ambiguous-placement-test`, and `--empty-evidence-test`.

## Existing temporal evidence and the user's requested semantics

Accepted discrete occupancy should persist through weak observations; a small
within-intersection adjustment may update continuous geometry without changing
that occupancy. Expected placement and legal captures constrain transitions.
Sustained positive unexpected changes warrant a mismatch; uncertainty alone must
not overwrite the accepted position. Hand/geometry/laser admission remains
independent of that game-state belief.

The current code already has useful parts of this distinction:

- PhysicalAI stores accepted cells and verified camera context. Ordinary weak
  unchanged readings may retain those labels, but a new placement's neighboring
  uncertainty previously triggered a stricter blanket veto.
- EstablishedStoneTracker stores geometry separately and supports unique
  same-color associations/nudges. It requires strong fresh geometry on every
  delivered frame. There is no79 track anywhere in this recording; nearby tracks
  are97 and later98. A pending target's track is not proof the game accepted it.
- OccupiedReference stores actual image patches, quarantine, white origins and
  anchors. It can revalidate current patches across three fresh frames/0.4s.
  It is not just a saved-label cache. The persisted archive here belongs to the
  older camera0x110.../game0E6D..., not current0x210.../gameD710...; it correctly
  resolves zero current readings.

Simply enabling that old archive or creating a copy of saved labels is invalid.
Even a new identity alone would not fix this sample: existing Patch.sample
returns nil for P17 in earlier independently EMPTY.8 frames1/3/4 and current1862,
because its fixed larger patch includes bright White97 pixels. Black79 patches
exist but fail matching, including changes to lower samples after White98 was
placed. P17 has1,398 EMPTY.8 and6 EMPTY.833 observations in this recording, but
none at the existing automatic-refresh .9 threshold.

A bounded follow-up should reuse these mechanisms, not create a second game
truth: associate accepted-observation provenance with the existing position,
retain visibility per sampled region instead of rejecting an entire crowded
patch, and revalidate current changes with geometry/lighting/occlusion context.
Stable within-cell pose changes can update geometry while occupancy remains
accepted; an across-intersection move, disappearance, opposite color or extra
object must challenge it with current evidence. Perfect raw pixel equality is
not the intended identity rule. No new temporal cache is wired in this narrow
batch; root owns the authorized transition integration.
