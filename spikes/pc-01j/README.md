# PC-01J — Minimal CPU ZeeZ source reuse

PC-01I operator preflight: hash verified, 14,511,208 bytes, expected portable package entries (cpuzeez.exe, PawnIO installer/modules and PresentMon); registry/library/driver indicators all NotFound; Execution NOT_RUN. This does not prove absence of privileged access. The full portable binary is **not approved to run on the corporate desktop by this spike**.

Decision: isolate the standalone CPUID decoder rather than execute the entire suite or build its 425-entry workspace. Exact upstream file `crates/platform/src/cpu/x86.rs` from [commit 1dd83816243d00e31e588fc68fbc3f66a6c998aa](https://github.com/joaoregis/cpuzeez/blob/1dd83816243d00e31e588fc68fbc3f66a6c998aa/crates/platform/src/cpu/x86.rs), copied unmodified into `vendor/x86.rs`; MIT option of upstream dual license selected, preserved in vendor/LICENSE-MIT. Source contains no third-party crate references; direct CPUID intrinsics only in the reviewed module. The wrapper invokes vendor/brand/signature/instructions/cache decoding, not full dumps or any hardware backend. No PawnIO, PresentMon, GUI, updater, network, installation, benchmark or stress path. CPUID flags are hardware-reported, not proof of OS-enabled instruction usability. Cache descriptors describe the executing logical CPU; hybrid/multi-socket coverage not claimed. No serials or raw CPUID dumps emitted by wrapper. No dependencies besides standard library; no Cargo build scripts. Source review is not runtime validation.

Build in an approved isolated Windows x64 test environment with existing Rust 1.95+ (MSVC toolchain/linker configured), from this folder:
```powershell
rustc --edition=2024 --test main.rs -o cpuid-tests.exe
.\cpuid-tests.exe
rustc --edition=2024 -C opt-level=2 main.rs -o pc-insight-cpuid.exe
.\pc-insight-cpuid.exe
```
Upstream test performs real read-only CPUID queries; use an approved test environment. Wrapper tests cover JSON escaping only. Neither compilation nor execution performed by assistant; environment has no Rust compiler. Do not install Rust or run the original ZIP on the corporate machine just to complete this gate. Use a separate authorized build environment, then compare results with Windows CIM before integrating. No binary distributed. No runtime cost committed. PC-01 remains open.
