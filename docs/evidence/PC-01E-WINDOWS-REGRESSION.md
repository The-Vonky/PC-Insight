# PC-01E — Windows regression evidence
2026-12-15 | Baseline 1512c3ea3249708847d3871f6c79d4bf1f2e6033.

Operator terminal: `24 space rule cases passed (pt-BR and en-US).` Saved RUN-01 report replay: physical memory module sum 16 GiB, system reported 15.94 GiB, no RAM alert; C: 1.9% free reported as Alta; two disk reliability counters unavailable; battery unavailable on operator-confirmed desktop. No new collection performed. The absence of an E: alert in the corrected replay does not establish its present capacity. Locale-dependent conversion was the likely cause of the regression; removing string conversion restored expected output. No independent hardware accuracy, SMART verdict, stress or performance validation claimed.

Next gate: externally approved smartctl, read-only health collection, explicit unknown and partial states, no automatic installation or elevation. PC-01 remains open.
