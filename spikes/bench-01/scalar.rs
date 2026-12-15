//! Extracted scalar CPU kernel from CPU ZeeZ, commit 1dd83816243d00e31e588fc68fbc3f66a6c998aa.
//! Copyright (c) 2026 Joao Regis and cpuzeez contributors. MIT; see LICENSE-MIT.
//! Only a bounded correctness fixture; no benchmark runner, score, stress, or CLI.
#![forbid(unsafe_code)]
use std::sync::OnceLock;

const LANES: usize = 16;
const TABLE_BITS: u32 = 14; // 16 K x u32 = 64 KB
const MASK: u32 = (1 << TABLE_BITS) - 1;
const R: f64 = 3.9; // logistic map in its chaotic regime: x stays in (0, 1)
const M1: u32 = 0x85eb_ca6b;
const M2: u32 = 0xc2b2_ae35;

#[derive(Clone, Copy)]
#[repr(C, align(64))]
struct State {
    h: [u32; LANES],
    idx: [u32; LANES],
    x: [f64; LANES],
    y: [f64; LANES],
}

impl State {
    fn new(seed: u32) -> State {
        let mut s = State { h: [0; LANES], idx: [0; LANES], x: [0.0; LANES], y: [0.0; LANES] };
        for l in 0..LANES {
            s.h[l] = fmix(seed ^ l as u32);
            s.idx[l] = s.h[l] & MASK;
            s.x[l] = 0.1 + l as f64 / 32.0;
        }
        s
    }

    fn checksum(&self) -> u64 {
        let mut c = 0u64;
        for l in 0..LANES {
            c = c.rotate_left(7) ^ (self.h[l] as u64) ^ ((self.idx[l] as u64) << 32);
            c = c.rotate_left(13) ^ self.x[l].to_bits() ^ self.y[l].to_bits().rotate_left(29);
        }
        c
    }
}

fn fmix(mut h: u32) -> u32 {
    h ^= h >> 16;
    h = h.wrapping_mul(M1);
    h ^= h >> 13;
    h = h.wrapping_mul(M2);
    h ^ (h >> 16)
}

fn table() -> &'static [u32] {
    static T: OnceLock<Vec<u32>> = OnceLock::new();
    T.get_or_init(|| (0..1u32 << TABLE_BITS).map(|i| fmix(i.wrapping_mul(0x9E37_79B9) ^ 0x5bd1_e995)).collect())
}

/// Reference definition of one step; the SIMD versions mirror it lane-wise.
fn steps_scalar(s: &mut State, t: &[u32], n: u64) {
    for _ in 0..n {
        for l in 0..LANES {
            let i = t[((s.h[l] ^ s.idx[l]) & MASK) as usize];
            s.idx[l] = i;
            s.h[l] = fmix(s.h[l].wrapping_add(i));
            let x = s.x[l];
            s.x[l] = R * x * (1.0 - x);
            s.y[l] = s.y[l] * 0.5 + s.x[l].sqrt();
        }
    }
}


/// Fixed upstream correctness vector. Not a measured performance score.
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn upstream_scalar_checksum() {
        let mut s = State::new(1);
        steps_scalar(&mut s, table(), 10_000);
        assert_eq!(s.checksum(), 0x6a50_f582_8004_c498);
    }
}
