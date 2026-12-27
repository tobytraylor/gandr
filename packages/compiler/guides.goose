// Compiler-owned documentation queries. All payload bytes are linked constants;
// this entry must stay independent of project/configuration/filesystem state.
namespace compiler_guides;
import std;
import json;
import guide_data from "../../build/compiler-guides";

fn envelope(out: u8[>..]&, kind: const u8[:]) {
    out.append("{\"schemaVersion\":1,\"compilerBuildId\":"); json::format_string(out, guide_data::compiler_build_id());
    out.append(",\"guideSetHash\":"); json::format_string(out, guide_data::guide_set_hash());
    out.append(",\"kind\":"); json::format_string(out, kind);
}

fn error(code: const u8[:], message: const u8[:], as_json: bool) {
    var out: u8[>..] = [];
    if as_json {
        envelope(out, "error"); out.append(",\"error\":{\"code\":"); json::format_string(out, code);
        out.append(",\"message\":"); json::format_string(out, message); out.append("}}\n");
    } else { format(out, "gsxc guide: ", message, "; use --guide list\n"); }
    write_stderr(out); exit(2);
}

fn available_topics() -> u8[>..] {
    var out: u8[>..] = [];
    for i in guide_data::count() {
        if i > 0 { out.append(", "); }
        out.append(guide_data::id(i));
    }
    return out;
}

fn topic_id(value: const u8[:]) -> bool {
    if value.len == 0 || value.len > 64 || value[0] == '-' { return false; }
    for c in value {
        if !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-') { return false; }
    }
    return true;
}

fn run<T>(argv: T[:]) {
    var as_json = false;
    for item in argv { if item == "--json" { as_json = true; } }
    if argv.len > 2 { error("invalid-arguments", "expected at most one topic and one --json flag", as_json); return; }
    var seen_json = false; var seen_topic = false; var topic: u8[>..] = []; topic.append("start");
    for item in argv {
        if item == "--json" {
            if seen_json { error("invalid-arguments", "--json may be specified only once", as_json); return; }
            seen_json = true;
        } else {
            if seen_topic || !topic_id(item) { error("invalid-arguments", "expected a guide topic or list and optional --json", as_json); return; }
            topic.clear(); topic.append(item); seen_topic = true;
        }
    }
    if topic == "list" {
        if as_json { write_stdout(guide_data::index_json()); write_stdout("\n"); }
        else { write_stdout(guide_data::index_text()); }
        return;
    }
    var selected: i64 = -1;
    for i in guide_data::count() { if guide_data::id(i) == topic { selected = i; break; } }
    if selected < 0 {
        var message: u8[>..] = [];
        format(message, "unknown guide topic: ", topic, "; available topics: ", available_topics());
        error("unknown-topic", message, as_json); return;
    }
    if !as_json { write_stdout(guide_data::body(selected)); return; }
    var out: u8[>..] = []; envelope(out, "card"); out.append(",\"topic\":"); out.append(guide_data::topic_json(selected));
    out.append(",\"body\":"); json::format_string(out, guide_data::body(selected)); out.append("}\n"); write_stdout(out);
}
