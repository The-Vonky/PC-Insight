# SAFETY-04 — Console host observed

Operator retry at d858e5a failed with Unexpected job member image: conhost. This identifies the auxiliary process name, not its full path or a containment failure. No descendant scenario passed. Previous 79 cases remain confirmed.

Correction permits at most eight job members, exactly two expected System32 Windows PowerShell workers and optional exact System32 conhost.exe paths. Every observed process must be a verified member of the specific job; unknown images, duplicate IDs, missing required workers, or incomplete enumeration fail closed. Requires a stable observed identity list for 300 ms and checks all snapshot members' exits using retained handles after supervisor close or abrupt exit. No global process-name kill, no relaxed endpoint policy. Snapshot does not establish universal coverage of late-starting or escaping descendants. No code compiled or executed by assistant. Retest on authorized Windows host. Stress remains BLOCKED.
