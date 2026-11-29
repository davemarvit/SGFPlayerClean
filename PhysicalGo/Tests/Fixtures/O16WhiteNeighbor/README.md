# O16 / P17 recorded-frame controller fixture

Fourteen distinct camera frames1848–1862 (1850 has no analysis event) from
`Diagnostic 2026-11-28 23-26-04 1B5125FE`, captured at their original monotonic
timestamps. `provenance.json` pins PNG hashes and producer source hashes. Raw PNGs
remain in the retained recording; none are copied here.

`originalReadings` are the installed26164e4 results. Candidate readings/proofs are
outputs of `ReplayWhiteNeighborEvidence.swift` from those exact images. Only
point78 changes. Thirteen frames gain a same-image proof;1857 retains original
uncertainty because its smaller outline cannot explain enough sample pixels.
This legitimate abstention is deliberately retained.

The controller fixture reconstructs the recorded pending12-move position in a
private temporary directory and uses a synthetic clock. It does not claim an
exact original controller checkpoint or physically measured speedup. Its Black
case changes the turn/color explicitly to test consumer symmetry; it is not a
second physical recording. The original mode preserves unmasked same-frame
proofs and removes only the newly supported masked proof.

These tests exercise the pre-persistence controller contract at26164e4. A future
accepted-state transition policy may independently resolve unchanged weak
neighbors without this proof. Such integration may legitimately change the
original/missing-proof expectations; it must not restore invalidated pixel
receipts or accept actual competing extra/halfway/wrong-color objects.
