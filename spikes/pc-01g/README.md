# PC-01G — ATA live collection spike
2026-12-15. Smartmontools 7.5 x64 reported by operator; scan identified two ATA devices. 11 synthetic SMART cases passed previously. Binary provenance/signature not independently verified by the assistant; operator must use authorized official binary. No redistribution or automatic installation.

From repo root, non-elevated PowerShell, after approval:
```powershell
.\spikes\pc-01g\Read-SmartAta.ps1 -Device /dev/sda,/dev/sdb | ConvertTo-Json -Depth 8
```

Uses fixed -j -a -d ata flags to read SMART and logs. May wake a disk; no self-test, benchmark, SMART enablement or elevation. 30-second child-process deadline plus bounded cleanup/stream wait; not a sandbox. Incomplete and failed reads remain explicit. Only selected numeric metrics emitted; no raw stdout, serial, WWN or logs exported. ATA raw attribute IDs 5,187,197,198,199 are vendor-specific evidence, not universal failure counts. Device names not yet mapped to Windows disk IDs/volumes. The script is new and has not been tested on Windows; physical validation pending. Smartmontools GPL-2.0-or-later per reported version; packaging/license gate remains open.
