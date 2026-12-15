# THERMAL-02 / TELEMETRY-02 — grouping and consolidation

2026-12-15, baseline db073a7. Operator returned two Reported ADL entries with identical PciGroupHint 1 and 49.5 C, ADL code 0, OD5. PASS for grouping hint on one machine. This does not establish physical GPU count or Windows adapter mapping. CPU temperature not collected; stress blocked.

New optional passive report integration reuses the existing 5-sample Windows and 3-sample GPU collectors sequentially, with optional AMD read as a separate explicit switch. Summary uses observed valid values only, includes expected coverage and preserves zero. Raw samples and separate timestamps retained locally. Existing report without flags does not start telemetry. No benchmark or new driver. Eight summary tests written but not executed yet. New integration not tested in Windows. Means are unweighted sample means, not time-weighted; no guaranteed global deadline. Temperature remains snapshot, not a safety watchdog. No automatic elevation. Only use AMD switch with approved driver query. PC-01 remains open.

Run from repo root: `.\spikes\telemetry-02\Test-SummaryRules.ps1`, then `Build-CombinedReport.ps1` with prior required parameters plus `-IncludeTelemetry -IncludeAmdThermal`. Validate Telemetry.Summary, Telemetry.AmdThermal, and HTML. No raw corporate reports committed.
