# C4 appearance history recovery — offline candidate

The attended 0.281 C4 stall had two separate gates. Before restarting the camera,
worker completion rejected alignment with `no grid fit; insufficient distributed
line support`, while reporting clear hand and no exposure failure. Cold camera
acquisition recovered qualification without a new calibration. Then the actual
controller located Black 319 confidently and centrally but withheld its transition
because neighboring 299,318,337 were uncertain. Its appearance baseline had been
lost across camera authority changes. This change does not alter grid fitting or
claim to fix the first gate.

An immutable, same-session, same-camera/reference-context image can now remain as
*dormant comparison history* across a broker epoch change or an explicit alignment
interruption. It grants neither camera freshness nor laser permission. Before
using it again, the normal controller must admit new clear-hand, dark, calibrated,
original-timestamp broker frames. Three unique comparisons over at least 0.45 s,
with no gap exceeding 0.6 s, must establish:

- unchanged dimensions and at most 0.20 cell grid displacement at nine distributed
  positions;
- at least 90% matching unchanged patches overall and 80% in each 3×3 board region,
  with at least four samples per region;
- matching patches for **every unchanged occupied intersection**, independently
  of whether the raw detector now reports UNKNOWN;
- no confident contradiction of a previously known unchanged stone.

The retained image and labels remain the original ones; only eligibility in the
new epoch is restored. Context/session changes, pose change, failed comparison,
new game, finish and failure discard eligibility. Existing per-point appearance,
positive-object, strong-quarantine, legality and three-frame move witnesses still
apply. Hand/lighting/stale/foreign-frame events cannot advance requalification.
Controlled Pause/Resume retains dormant history but does not promote a previously
dormant image just because cancellation created another epoch.

No image persistence is introduced. After process relaunch there is no such
baseline. For an already visible **unaccepted** Black stone, the attended fallback
is to pause, temporarily lift only that unaccepted stone, relaunch while that
intersection remains empty, obtain fresh verification of the saved board under
explicitly confirmed physical-OFF authority, and reapply that same move. The
attended installed 0.281 test verified this: initial Resume retained the existing
319 challenge; cold relaunch with C4 empty reverified 22 moves; reapplying C4 automatically
committed exactly point 319 as move 23 and produced White 316 (C7) as move 24. This validates
the workaround on the existing binary, not this candidate. This is a user-attended workaround, not an instruction to reset
or alter recorded stones. A new physical-OFF assertion after relaunch remains
required; no controller OFF receipt is fabricated.

## Evidence and limits

Artifacts are under
`/Users/Dave/Documents/SGF PLayer/work/c4-qualification-review-20261130`.
The saved E6 photo contains the confirmed 20-move position; the saved C4 photo has
the later 22-move position plus unaccepted Black 319. Comparing the correct two
logical positions excludes two intervening moves: 358/359 remaining patches
match across all regions. Point 319 changes, while 299/318/337 match and have no current
White-dome or marked-body signal. A shifted-grid control and brightness-change
control reject. These are actual saved pixels with synthetic comparison timing,
not a physical acceptance test.

Final candidate tests pass 83 history/recovery checks and 139 manual-placement
checks on the same immutable runtime `199cb71dd0ad`. The final 83-check source
fails exactly two intended recovery assertions against baseline `114a27`.
Independent read-only source review found no actionable issue. Full source and
runner receipts are recorded in the artifact validation report. A real-photo
hybrid replay attempted synthetic intermediate 21/22 images but was refused before
reaching C4. That failed setup is retained; it is **not** proof of end-to-end C4
acceptance. The candidate remains bounded offline evidence, with current physical
acceptance and the underlying intermittent grid-qualification issue unresolved.
