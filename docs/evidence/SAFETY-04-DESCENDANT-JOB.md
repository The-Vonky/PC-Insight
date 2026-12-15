# SAFETY-04 — Descendant lifecycle simulation

2026-12-15: operator confirmed SAFETY-03 at 39c9e28, atomic membership confirmed and child exit confirmed in both scenarios (16 ms graceful, 11 ms abrupt). 79 cases passed across prior runs. Not latency guarantees.

New isolated x64 spike derives from validated atomic job creation, launches a fixed sleeping child which launches exactly one fixed sleeping descendant. Uses QueryInformationJobObject class 3 to observe two members before handshake; the separate harness retains both process handles and checks exit on graceful/abrupt supervisor exit. No arbitrary commands accepted; no breakaway flags, driver installation, hardware access or generated stress workload. EncodedCommand is used solely for deterministic quoting of the fixed PowerShell command; no execution policy bypass or obfuscation intent. The source is plain text. If policy blocks execution, stop. New code uncompiled and untested on Windows. Tests do not establish universal containment, kernel recovery, real watchdog or validated thermal thresholds. CPU thermal provider unresolved. Stress authorization remains BLOCKED.

Run `.\spikes\safety-04\Test-DescendantJob.ps1` from repo root on authorized test workstation. Two additional cases pending.
