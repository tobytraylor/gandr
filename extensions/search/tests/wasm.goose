import search from "../src";
const INDEX: const u8[:] = "SEARCH2\nDOC\t0\t/docs/signals#count\tSignals\tCount\tSignals update their dependents.\nDOC\t1\t/docs/other\tOther guide\t\tA signal appears in body text.\nTERM\tsignals\t0\t100\nTERM\tsignal\t1\t10\n";
export fn query_count() -> i64 { var out: u8[>..] = []; return search::query(INDEX, "sig", 8, out); }
export fn index_size() -> i64 { return INDEX.len; }
fn main() {}
