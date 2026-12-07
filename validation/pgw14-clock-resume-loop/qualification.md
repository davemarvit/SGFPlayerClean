# PG-W14 clock-resume loop qualification

The headless recorder runner passed 25 checks on the tracked 86-move incident and its clock, pending-history and review sidecars. All four inputs are unchanged from installed native commit `423b678d8d8d10ef8b2ad5b848746a4ede635427`. The runner compiles 67 byte-identical production inputs from the signed native build inventory. The original AppKit runner still invokes all 12 legacy incident assertions through the shared test helper and keeps its rendering and other clock tests. An independent reviewer checked the test source and reran the pinned binary in separate temporary storage. All 25 checks passed again. [Qualification pins](qualification.json)

The shared test now covers two different save boundaries.

- The original case reviews the saved balances, verifies the pending board, reopens the resulting recording and exercises its next timed turn.
- The added case agrees to the balances and saves **before** any verification view. The saved SGF still has 86 moves. A fresh recorder restores pending #87 and #88 as reviewed with unknown press times, leaves the agreed balances intact, and does not require a second timing review. Ordinary Resume waits for fresh board evidence. Repeating the acknowledged board leaves the clock at turn 88. The following black move advances it to 89 and creates exactly one estimated press. Repeated views of that board retain the same press and do not backfill the times for 87 or 88.

The test checks White's agreed balance at the exact #89 press and the elapsed debit by the time recognition completes. It separately checks the retained period and stone counters. No timer reset or recognition lag can satisfy this assertion by moving the switch to publication time.

The first added fixture saved after board verification, by which time the recorder had correctly committed 87 and 88 and removed the provisional receipts. It was moved to the earlier save boundary while the original post-verification case was preserved. The second attempt exercised the new boundary and exposed an incorrect assertion comparing White's live balance after recognition with its exact balance at the press. The saved evidence showed one #89 press and 0.630 seconds of ordinary White time elapsed after it. The final test compares both timestamps and balances. Both changes were confined to the test.

The passed check establishes the persistence and subsequent accounting of acknowledged pending turns for this metadata fixture. It does not establish how the 0.156 app exported a recording **before** clock review. The current serializer can emit agreed-balance `BL/WL/OB/OW` properties for committed reviewed moves with nil press estimates. Acknowledged balance snapshots and measured turn timestamps are separate evidence. Arbitrary historical SGF comment and export semantics remain outside this check.

No production code, live game file or camera recording changed. The AppKit renderer, installed app and hardware were not run.
