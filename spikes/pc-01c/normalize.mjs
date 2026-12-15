// Experimental offline adapter. No dependencies, hardware access, I/O or execution.
function normalizeInventory(report) {
  if (!Array.isArray(report) || report.length > 512) throw new Error("Invalid report root");
  const metrics = [
    ["cpu.logical_threads", "Processors", "Number of threads", 1, 1048576],
    ["cpu.sockets", "Processors", "Number of sockets", 1, 65536],
    ["gpu.adapter_count", "Graphics", "Number of adapters", 0, 65536]
  ];
  const observations = metrics.map(([metric, section, field, min, max]) => {
    const candidates = report.filter(s => s && typeof s === "object" && s.title === section);
    const base = { metric, unit: "count", source: { engine: "cpuzeez", revision: "1dd83816243d00e31e588fc68fbc3f66a6c998aa", section, field } };
    const result = (status, reason) => ({ ...base, status, reason });
    if (!candidates.length) return result("unavailable", "section_missing");
    if (candidates.length !== 1) return result("invalid", "duplicate_section");
    const nodes = candidates[0].nodes;
    if (!Array.isArray(nodes) || nodes.length > 4096) return result("invalid", "invalid_nodes");
    const fields = nodes.filter(n => n && typeof n === "object" && n.kind === "field" && n.key === field);
    if (!fields.length) return result("unavailable", "field_missing");
    if (fields.length !== 1) return result("invalid", "duplicate_field");
    const raw = fields[0].value;
    if (typeof raw !== "string" || !/^(0|[1-9][0-9]{0,6})$/.test(raw)) return result("invalid", "invalid_integer");
    const value = Number(raw);
    if (!Number.isSafeInteger(value) || value < min || value > max) return result("invalid", "out_of_range");
    return { ...base, status: "reported", value };
  });
  return { schema_version: "0.1.0", verification: "unverified_input", observations };
}
export { normalizeInventory };
