//! Bounded memory correctness fixtures, adapted from CPU ZeeZ src/membench.rs.
//! Upstream 1dd83816243d00e31e588fc68fbc3f66a6c998aa; Copyright (c) 2026 Joao Regis and cpuzeez contributors.
//! MIT; see LICENSE-MIT. No timed benchmark, executable runner, or hardware access.
#![forbid(unsafe_code)]
#![cfg(test)]

const LINE: usize = 64;
const MAX_LINES: usize = 128; // 8 KiB fixture ceiling; not a runtime benchmark budget.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(C, align(64))]
struct Line([u64; 8]);

fn splitmix(s: &mut u64) -> u64 {
    *s = s.wrapping_add(0x9E37_79B9_7F4A_7C15);
    let mut z = *s;
    z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
    z ^ (z >> 31)
}


#[inline(always)]
fn sum_body(b: &[Line]) -> u64 {
    let mut acc = [0u64; 8];
    for l in b {
        for (a, &x) in acc.iter_mut().zip(&l.0) {
            *a = a.wrapping_add(x);
        }
    }
    acc.iter().fold(0, |a, &x| a.wrapping_add(x))
}


// Adaptation: use checked indices rather than upstream raw pointers.
// Different traversal methodology: do not compare latency with upstream.
fn build_chain(buf: &mut [Line], seed: u64) -> Option<usize> {
    let n = buf.len();
    if !(2..=MAX_LINES).contains(&n) { return None; }
    let mut perm: Vec<usize> = (0..n).collect();
    let mut rng = seed | 1;
    for i in (1..n).rev() {
        perm.swap(i, (splitmix(&mut rng) % (i as u64 + 1)) as usize);
    }
    for i in 0..n { buf[perm[i]].0[0] = perm[(i+1)%n] as u64; }
    Some(perm[0])
}
fn next(buf: &[Line], index: usize) -> Option<usize> {
    let next = usize::try_from(buf.get(index)?.0[0]).ok()?;
    (next < buf.len()).then_some(next)
}
fn fill(buf: &mut [Line], value: u64) -> Option<usize> {
    if !(2..=MAX_LINES).contains(&buf.len()) { return None; }
    buf.fill(Line([value;8]));
    Some(buf.len()*LINE)
}
fn copy_half(buf: &mut [Line]) -> Option<usize> {
    if !(2..=MAX_LINES).contains(&buf.len()) || buf.len()%2!=0 { return None; }
    let (src,dst)=buf.split_at_mut(buf.len()/2);
    dst.copy_from_slice(src);
    Some(2*src.len()*LINE)
}

#[test]
fn chain_visits_each_line_once() {
    for n in [2,3,64,128] {
        let mut buf=vec![Line([0;8]);n];
        let start=build_chain(&mut buf,42).unwrap();
        let mut seen=vec![false;n];
        let mut p=start;
        for _ in 0..n {
            assert!(!seen[p]);
            seen[p]=true;
            p=next(&buf,p).unwrap();
        }
        assert_eq!(p,start);
        assert!(seen.iter().all(|&s|s));
    }
}
#[test]
fn rejects_invalid_chain_index() {
    let buf=[Line([2;8]);2];
    assert_eq!(next(&buf,0),None);
    assert_eq!(next(&buf,3),None);
}
#[test]
fn read_sum_matches_reference() {
    let b=[Line([1;8]);64];
    assert_eq!(sum_body(&b),512);
}
#[test]
fn fill_writes_fixture_only() {
    let mut b=[Line([0;8]);64];
    assert_eq!(fill(&mut b,3),Some(4096));
    assert_eq!(sum_body(&b),1536);
}
#[test]
fn copy_counts_both_directions() {
    let mut b=[Line([0;8]);64];
    b[..32].fill(Line([5;8]));
    assert_eq!(copy_half(&mut b),Some(4096));
    assert_eq!(sum_body(&b),2560);
}
#[test]
fn rejects_oversize_and_odd_copy() {
    let mut b=[Line([0;8]);129];
    assert_eq!(build_chain(&mut b,42),None);
    assert_eq!(fill(&mut b,1),None);
    assert_eq!(copy_half(&mut b[..3]),None);
    assert_eq!(sum_body(&b),0);
}
