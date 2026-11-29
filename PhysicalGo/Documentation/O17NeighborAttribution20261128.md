# O17 neighbor ambiguity: exact replay and later contrast

## Result and scope

The retained November 27 failure is reproducible on installed native source
`7188dc4ddd613f158cc2418ce8c7844cdcd66f33`. White at canonical point97
(row5,col2, displayed O17 in the attended orientation) has a strong, uniquely
assigned outline. Its assignment offset is zero. Uncertain expected-empty
neighbors78 and98 independently prevent confirmation. This is not evidence that
the player placed O17 at the wrong intersection.

No recognition policy, threshold, history, timing, calibration or hardware was
changed by this investigation. Presentation-only commit `1e45dfc` distinguishes a
located stone from unresolved nearby crossings and preserves the existing
`ambiguous_new_stone` outcome and confirmation-witness reset.

## Exact failed replay

Original recording, retained without changes:

`/Users/Dave/SGFPlayerClean-worktrees/requirements-integration-20261126/PhysicalGo/Captures/Diagnostics/Diagnostic 2026-11-27 09-32-36 07AA5D7E`

Input metadata is `pg23-offline-diagnosis/exact-recorded-frames.json` beneath:

`/Users/Dave/Documents/SGF PLayer/work/morning-readiness-20261127/attended/1795800002735537000`

| Recording frame | Broker frame | Original capture uptime | Neighbor78 | Neighbor98 |
|---|---:|---:|---|---|
|2040|9520|2163310.9626668757|UNCERTAIN .6667|UNCERTAIN .74194|
|2136|9616|2163320.5547002503|UNCERTAIN .75|EMPTY .80645|
|2201|9681|2163327.0427002925|EMPTY .75|UNCERTAIN .70968|

The runner uses each recorded PNG, original capture timestamp, reference PNG,
reference calibration and **operation calibration**. It runs an instrumented
copy of the original detector plus the immutable original module and asserts
all361 raw readings are identical. All three assertions pass; the key readings
also reproduce the recorded results. It does not replay the original controller
checkpoint or measure new temporal acceptance.

`StoneGeometry.excludesAdditionalStone` is actually called for the uncertain
neighbors; neither is excluded from refinement by the blocked set. Its first
failing guard is the body support of a feasible competing-stone hypothesis:

- Point78: hypothetical center(2.075,3.7),42/50 matching wood samples (.84), below
  the existing .85 requirement. This repeats in frames2040 and2136. Most failed
  samples are at rows3.36–3.44, below the admitted White59 outline whose center is
  (2.12,2.76), radii(.42,.4452). Its mask does not cover those samples.
- Point98: hypothetical center(2.925,4.625),43/58 matching samples (.7414). This
  repeats in frames2040 and2201. Most failures are at rows4.36–4.44, below Black79.
  Black79 has a strong stone label but no admitted outline; the primary fit has
  quality approximately .743 and minimum search radius .32. Only White97 supplies
  a nearby admitted mask for98.

These are **first failing hypotheses**, not minimum support over all hypotheses.
The sampled regions suggest adjacent stone body/edge/shadow attribution merits
investigation, but their locations alone do not prove which pixels are wood or
exclude an additional object. Promoting Black79's rejected fit or lowering .85
would not establish that proof. Neither change was made.

## Successful later observation: distinct provenance

Root's November28 dark baseline confirmed the position0.578s after the first
observed event, with four witnesses spanning0.614s and no ambiguous-new-stone
outcome. The reference PNG remained byte-identical:
`78f5ad29ea96ca3e3e5ea62516613e3034d87a7ddbbdb6def3a677d75b790b7f`.
This was the unchanged installed native source; it is not a fix measurement.

Root outcome and trace:
`/Users/Dave/Documents/SGF PLayer/work/morning-readiness-20261127/attended/1795931136932478000/dark-placement`.

The associated recording began **after** confirmation. Its frame1 is useful
contrast evidence, not first-acceptance pixels:

- Recording: `Diagnostic 2026-11-28 21-46-28 FEFFAC78`, under the same Diagnostics
  directory as above; frame `frames/000001.png`.
- Original capture uptime2189925.7469002507.
- PNG SHA256 `ad0530e31a52da9e4db853dca6b1609dd7c2deaed72a2bc7da6bd44c176dfe54`.
- Recorded78 is EMPTY .8;98 is EMPTY .93548;97 is White1.
- Current calibration and reference calibration exactly equal failed frame2040.
- White97 remains strongly outlined (quality .99657); Black79 still has no
  admitted outline. Thus this later success did not require repairing Black79's
  outline. The neighboring readings themselves differ.

A detector replay of this later frame has **not yet run**; only its original
recorded analysis metadata was inspected. Do not attribute the difference to
lighting, camera movement or a specific pixel predicate without that comparison.

## Durable artifacts and validation

`pg23-neighbor-replay-20261128` beneath the first attended evidence directory
contains the exact instrumented Swift sources, original compile command, three
raw replay results, bounded log and SHA256 manifest. It also contains the later
frame metadata and the presentation-helper test log. Original raw images were
not copied or altered. The initial runtime used was `fb2ed65bb4f6dd7718ec930c68333fd84557203485a6cde540a06ba73bf90bf7`;
all178 source inputs and361 runtime artifacts were hash-verified before use.

Presentation helper:58 checks passed, including the retained600-frame startup
sequence. New actual-controller cases cover human and pending AI placements,
strong outline versus no outline, the exact neighbor indices, unchanged clocks
and history, and eventual clear recovery. Those cases await root's combined
module run (`--ai-ambiguous-placement-test`); no full app build or installation
was performed by this agent.

Any later recognition repair needs current-pixel attribution, competing Black
and White objects, partial/occluded objects, halfway placements, stale/wrong
source rejection and actual multi-fresh-frame controller tests. The located
stone, intended AI target, or saved empty history alone cannot authorize an
UNCERTAIN-neighbor exception. This issue remains open.
