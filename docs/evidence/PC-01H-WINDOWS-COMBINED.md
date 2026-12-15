# PC-01H — Windows integrated report smoke test

2026-12-15 | Baseline 0fc58ec5042aa43a3c8a2cf219f8025bd005c67a.

Operator confirmed first attempt at faab223 failed with Id binding error for Alta (PowerShell h/Get-History alias collision). Patch 0fc58ec renamed the HTML helper. After git pull, the same command returned paths for diagnostico-integrado.html and diagnostico-integrado.json and the local-report limitation message. No error reported. PASS for execution and reported file generation in this Windows session. Contents, visual rendering, file integrity and latest SMART fields not independently inspected. Prior 14/14 SMART and 24/24 space tests remain separately evidenced. No mapping between SMART devices and Windows volumes established. No benchmark or stress performed.

Next: inspect HTML, verify JSON structure and coverage, and evaluate pinned CPU ZeeZ headless collection as a separate read-only integration. No external executable automatically downloaded or started. PC-01 stays open.
