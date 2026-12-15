# PC-01G — Live ATA integration evidence
2026-12-15 | Baseline 98f70e001c7f8a6bf45276e95596ed90b2e305c1.

Operator terminal confirmed smartctl 7.5 x64 and two ATA devices from --scan. Read-SmartAta.ps1 completed and emitted two structured summaries. Both included temperature, operating hours and selected ATA raw attributes (187 and 199, both zero); capacity and rotation were null. Both reported ExitStatus 4, LeituraIncompleta true, Estado Indeterminado. No raw identifiers were exposed in the submitted output. Exact hardware metrics not retained here.

PASS: integration invocation, JSON parsing and preservation of partial state in this run. NOT PASS: complete SMART collection, device-to-volume mapping, independent measurement accuracy or health certification. Exit code 4 is bit 2: a SMART/ATA command failure or checksum error, not by itself a drive failure. Windows permission limitation is a hypothesis, not confirmed. Reference: https://manpages.debian.org/unstable/smartmontools/smartctl.8.en.html .

Next: inspect diagnostic messages locally using read-only -i -H -A and -q noserial on the known ATA devices; compare exit status and presence of verdict/capacity. Do not bypass security controls or automatically elevate. If missing admin rights is confirmed, compare against authorized elevated session or keep partial data. No stress/benchmark. PC-01 remains open.
