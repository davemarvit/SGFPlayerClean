# Camera publication-gap diagnostics — December 3, 2026

Status: source implemented and offline tested; NOT installed or physically tested. Hardware, camera and app remain off. Installed native e645a522/0.303 and host97106f4 remain unchanged.

The attended fault archive is `/Users/Dave/SGFPlayerClean/PhysicalGo/Captures/CameraLatency/1796338474971796000-fault-archives/first-fault-1796338933694353`. Camera callbacks and main delivery continued promptly after frame3135, while no later analysis completion/safety publication appeared before the fault. Frame3136 pixel preparation completed, and later frames entered the latest slot. This localizes the missing progress to analysis/submission/publication, but does not distinguish an in-flight stage from queue starvation. No cause is assigned to Vision or the pixel cache from this evidence. The guard's613.526ms age was measured before the later observer/archive timestamp; subtracting capture time from that observer time is not a clock inconsistency.

## Diagnostic changes

Set both `PHYSICAL_GO_CAMERA_STAGE_TRACE=1` and `PHYSICAL_GO_CAMERA_PROGRESS_TRACE=1`, with the existing absolute latency trace directory. Progress tracing is separately opt-in. It uses the existing bounded nonblocking trace writer; producers do no filesystem or JSON work.

- `camera_stage_progress` records start and each completed analysis/post-safety stage without waiting for the aggregate finish event. A missing next stage is a location for investigation, not proof of why it stalled.
- `camera_analysis_job` records full/pending queued and started work, current-ticket/capture-age rejection and pending publication offers. A publication offer is not confirmation that a manifest was written.
- Pending-slot replacement is labeled `coalesced_or_generation_changed`, not rejected: the helper's false return means no new callback ownership. The taken job's own timestamp and frame identity attribute queue time after replacement.
- Existing latest-slot events now explain missing/mismatched safety templates and unavailable publication tickets.

All original capture timestamps, age limits, worker-ticket fences, hand/lighting/alignment checks, cache decisions and game ownership remain unchanged. No new recovery behavior is included here.

## Validation

Independent read-only review found and root fixed the initial coalescing label. Final review found no substantive remaining issue.

- PhysicalLatencyTraceTests:49 checks, including unfinished-stage visibility and bounded event count.
- CameraStageTimingPipelineTests:28 default checks;33 progress-enabled;9 disabled;33 progress without original capture time. Includes a blocked consumer with replacement pending payload, latest-frame attribution and revocation; no fabricated capture timestamp.
- WorkerSafetyPublicationTests:61 checks in its normal optimized configuration.

Receipts/logs are in the parent work directory: `validation-final.log`, `validation-worker-optimized.log`, `pipeline-variants.json`. Preserve failed attempt logs: default compiler cache was sandbox-inaccessible; synthetic rectification needed macOS graphics services (same binary passed with access); debug worker fixture exceeded its five-second deadline, while normal optimized suite passed. Do not summarize that debug failure as a production defect or erase it.

Next attended diagnostic run must preserve first-fault traces and measure progress-tracing overhead. This candidate has not fixed the underlying analysis gap or established stable indefinite illumination.
