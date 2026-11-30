# B6 fresh empty-neighbor evidence — offline candidate

After White B8 was corrected to C7, the installed 0.281 app still withheld the sole
Black B6 candidate (canonical 336). The saved corrected and replaced photos locate
that Black confidently with centered geometry. Nearby empty intersections are
sometimes UNKNOWN or falsely White under glare. A prior appearance anchor exists,
but some neighboring patches changed even though current pixels positively show
exposed printed board. The anchored path previously ignored that existing optical
proof and required the earlier patch to match.

This candidate supplements appearance matching with the existing current-frame
exposed-board proof only for an ordinary human-Black decision: no pending placement
or capture, one legal noncapturing Black candidate, an existing same-session/context/
epoch anchor, and both anchor/verified labels previously empty at each supplemented
crossing. Known occupied cells must retain their patch or have a reliable same-color
reading and independent centered geometry. The reliable threshold for already-recorded
stones is the established 0.8; the newly played Black locator remains 0.94. Aliases,
coverage, current positive objects, strong quarantine, hand/dark/freshness and stable
frame witnesses remain blocking. The empty-proof computation and its thresholds do
not change. Diagnostics distinguish `appearanceMatchedOrExposedBoard` from simple
patch matching and list the newly demonstrated empty crossings.

After a qualifying move actually saves, and only if the exact accepted board matches
the noncapturing result in the current epoch, its witnessed image becomes the new
appearance anchor. Normal stationary verification then runs with no Black-decision
supplement and must confirm the board before requesting the engine. Save failure,
extra objects, alternate moves, captures or authority change cannot bind this image.
The fast path skips simulation/known-stone comparisons when no extra evidence is needed.

## Evidence and validation status

Three genuine photos are pinned in `Fixtures/B6FreshEmptyNeighbors`: 13:28:20 B6
present, 13:31:11 B6 lifted, 13:33:10 B6 replaced. Replays that start with the lifted
image reconstruct a baseline; they do not represent original capture chronology.
Repeated image delivery, clocks, clear-camera transport and the engine are synthetic.
The actual-model campaign separately exercises real camera analysis and broker paths.

The broad exploratory union accepted both real-photo controller cases and rejected
all added/wrong-object acceptance controls, but was narrowed before integration.
Scoped runtime 9b7ad80 retained the new-move 0.94 criterion for already-known stones;
that version **still failed** the replaced-photo controller and full-model cases.
Read-only actual-model introspection isolated known Black 62: changed patch, reading
0.92, centered shape quality0.869 and offset0.20. Known 317 passes; the required empty
neighbors have current exposed-board proof. Using the normal recorded-stone 0.8
criterion together with independent geometry fixes this identified predicate in
source; final exact combined-runtime acceptance remains required before claiming success.

The test suite covers both real present photos, unchanged lifted board, weak/strong 299
challenge alternatives, wrong target color, off-target stone loss/wrong color, loss
with injected confident color noise but absent geometry, and projected actual White
disks at three neighboring points with offsets 0/0.28/0.40. Added objects may themselves
classify UNKNOWN; their rejection remains required. The original 24-move prefix is
preserved, only 336 may be accepted, and follow-up stable checking must request one fake
engine operation. Existing history/manual-placement suites remain part of validation.

Artifacts: `/Users/Dave/Documents/SGF PLayer/work/b6-corrected-analysis-20261130` and
`/Users/Dave/Documents/SGF PLayer/work/b6-offline-replay-20261130`.
The original 299 challenge's weak/strong provenance is missing; genuinely strong
quarantine is deliberately not cleared by retained/fresh-empty fallback. No live
state, calibration, installed app, controller settings or hardware was changed.
