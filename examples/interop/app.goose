import std;
import json;
import join;

// Browser capabilities only. UI decisions, state, JSON parsing, and joining
// results all remain in Goose. The host copies strings before returning.
extern fn host_text(selector: const u8[:], text: const u8[:]);
extern fn host_fetch(generation: i32, slot: i32, url: const u8[:]);
extern fn host_cancel();
extern fn host_now() -> f64;
extern fn host_body_size() -> i64;
extern fn host_body(out: u8[>..]&);

var pair = join::Pair {};
var count:          i64     = 0;
var started:        f64     = 0.0;
var bytes_received: i64     = 0;
var ignored:        i64     = 0;
var last_first:     u8[>..] = [];
var last_second:    u8[>..] = [];

fn text_number(selector: const u8[:], n: i64) {
    var text: u8[>..] = [];
    format(text, n);
    host_text(selector, text);
}

export fn initialize() {
    host_text("#status", "Ready. Application state and handlers run in Goose Wasm.");
    text_number("#count", count);
}

export fn increment() -> i64 {
    count++;
    text_number("#count", count);
    return count;
}

// mode 0: normal; 1: HTTP failure; 2: larger payload; 3: malformed JSON;
// mode 4: valid JSON of the wrong shape; 5: over the application's body limit.
export fn start(mode: i32) -> i32 {
    host_cancel();
    join::begin(pair);
    started = host_now();
    bytes_received = 0;
    host_text("#status", "Loading both sources concurrently…");
    host_text("#first", "Waiting for source A (300 ms)");
    host_text("#second", "Waiting for source B (500 ms)");
    host_text("#total", "Waiting for both results");
    host_text("#elapsed", "—");
    var a: u8[>..] = [];
    var b: u8[>..] = [];
    format(a, "/api/a?mode=", mode);
    format(b, "/api/b?mode=", mode);
    host_fetch(pair.generation, 0, a);
    host_fetch(pair.generation, 1, b);
    return pair.generation;
}

export fn receive(generation: i32, slot: i32, status: i32) {
    if generation != pair.generation { ignored++; return; }
    if slot < 0 || slot > 1 { return; }
    let bit: i32 = if slot == 0 { 1 } else { 2 };
    if (pair.done & bit) != 0 { return; }
    let selector = if slot == 0 { "#first" } else { "#second" };
    var raw: u8[>..] = [];
    let size = host_body_size();
    var ok = status == 200 && size >= 0 && size <= 131072;
    var value: i64 = 0;
    if ok {
        host_body(raw);
        bytes_received += raw.len;
        var doc:     json::Node[>..] = [];
        var decoded: u8[>..]         = [];
        let root, error = json::parse(raw, doc, decoded);
        if root == null {
            ok = false;
            host_text(selector, "Invalid JSON response");
        } else {
            let v, valid = json::as_i64(json::member(root, "value"));
            let label, valid_label = json::as_string(json::member(root, "label"));
            ok = valid && valid_label;
            value = v;
            if ok {
                var summary: u8[>..] = [];
                format(summary, label, ": ", value, " · ", raw.len, " bytes parsed in Goose");
                host_text(selector, summary);
                if slot == 0 { last_first.clear(); last_first.append(raw); }
                else { last_second.clear(); last_second.append(raw); }
            } else { host_text(selector, "Response schema mismatch"); }
        }
    } else {
        host_text(selector, if size > 131072 { "Response exceeds 128 KiB limit" } else { "Request failed" });
    }
    if !join::accept(pair, generation, slot, ok, value) { return; }
    if !ok {
        host_text("#status", "A source failed; waiting for remaining work to settle.");
    }
    if join::ready(pair) {
        if pair.failed {
            host_text("#status", "Failed. Previous successful response data remains available.");
            host_text("#total", "Unavailable");
        } else {
            host_text("#status", "Complete. Both results joined in Goose.");
            text_number("#total", join::total(pair));
        }
        text_number("#elapsed", (host_now() - started) as i64);
    }
}

export fn cancel() {
    host_cancel();
    join::begin(pair);
    host_text("#status", "Cancelled");
    host_text("#total", "Cancelled");
}

export fn current_generation() -> i32 { pair.generation }
export fn completed_mask() -> i32 { pair.done }
export fn joined_total() -> i64 { join::total(pair) }
export fn has_error() -> bool { pair.failed }
export fn received_bytes() -> i64 { bytes_received }
export fn retained_bytes() -> i64 { last_first.len + last_second.len }
export fn ignored_completions() -> i64 { ignored }

export fn growth_probe(n: i64) -> i64 {
    var values: i64[>..] = [];
    for i in n { values.push(i); }
    return values.len;
}

export fn bounds_probe(i: i64) -> i64 {
    let values: i64[3] = [10, 20, 30];
    return values[i];
}

fn main() {}
