//! Minimal CPU Insight spike: pinned CPU ZeeZ CPUID module only, no driver or crates.
#![forbid(unsafe_code)]
#[cfg(not(target_arch = "x86_64"))]
compile_error!("This spike supports x86_64 only.");
#[allow(dead_code)]
#[path = "vendor/x86.rs"]
mod x86;

fn json_string(s: &str) -> String {
    let mut out = String::from("\"");
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            c if c.is_ascii_control() => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

fn main() {
    if x86::max_leaf() < 1 {
        println!("{}", r#"{"schema_version":"0.1.0","status":"unavailable","reason":"cpuid_leaf_1_missing"}"#);
        return;
    }
    let vendor = x86::vendor();
    let sig = x86::signature();
    let brand = x86::brand().map(|v| json_string(&v)).unwrap_or_else(|| "null".into());
    let instructions = x86::instructions(&vendor).iter().map(|s| json_string(s)).collect::<Vec<_>>().join(",");
    // Cache descriptors of the executing logical CPU; not a system-wide aggregate.
    let caches = x86::caches(&vendor).iter().map(|c| {
        format!(r#"{{"level":{},"kind":{},"bytes":{},"ways":{},"line_bytes":{},"sharing":{}}}"#, c.level, json_string(&c.kind.to_string()), c.size, c.ways, c.line, c.sharing)
    }).collect::<Vec<_>>().join(",");
    println!(r#"{{"schema_version":"0.1.0","status":"reported","source":"cpuzeez-cpuid","source_revision":"1dd83816243d00e31e588fc68fbc3f66a6c998aa","scope":"executing_logical_cpu","vendor":{},"brand":{},"family":{},"model":{},"stepping":{},"cpuid_instruction_flags":[{}],"cache_descriptors":[{}]}}"#,
        json_string(&vendor), brand, sig.family, sig.model, sig.stepping, instructions, caches);
}

#[cfg(test)]
mod tests {
    use super::json_string;
    #[test]
    fn escaped_json_string() {
        assert_eq!(json_string("a\"b\\c\n"), "\"a\\\"b\\\\c\\u000a\"");
    }
    #[test]
    fn empty_string() {
        assert_eq!(json_string(""), "\"\"");
    }
}
