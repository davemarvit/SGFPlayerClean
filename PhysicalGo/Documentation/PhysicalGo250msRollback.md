# Physical Go 250 ms rollback · December 26, 2026

This source checkpoint precedes the separate-process timing experiment. The tagged production configuration admits exposures strictly younger than 250 ms, reserves 10 ms for shutdown, uses the 100 ms serial dispatch budget and retains the 400 ms heartbeat watchdog.

| Component | Tag | Commit |
| --- | --- | --- |
| SGFPlayerClean · installed Build 416 source | physical-go-250ms-20261226 | faac4ab5764bbc21c694b200db1c7fd3108c8462 |
| DYNAMIXEL-Go-Pointer · installed driver and AimControl v44 source | physical-go-250ms-20261226 | 3edb86852b3214fe897acb74efb9a96aa2035002 |
| SGFPlayerClean · inactive Build 417 source | physical-go-250ms-20261226-417-staged | 256e87c69abbb10d08431439e30d58c72dba2cb2 |
| SGFPlayerClean · integration record | physical-go-250ms-20261226-docs | This commit |

The local execution repository retains its own label at 3f12e9e. The tags identify the source pair. Signed packages, prior rollback inputs, saved games, calibration, camera evidence and controller receipts remain separate local assets. Restore the installed pair through the existing release and rollback procedure. Never replace the saved game or calibration from a source checkout. Confirm the changed laser configuration before commissioning or live use. Consult the [integration checklist](IntegrationChecklist.md) for current state.
