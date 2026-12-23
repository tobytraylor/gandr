import std;
import os;
import record_function_model;
import record_function_model_owner;
import record_function_model_tasks;
import record_function_model_browser_tasks;
import async_tasks from "../../packages/runtime/tasks";
import async_tasks.async_values;
import async_tasks.async_frames;
namespace model = record_function_model; namespace owner = record_function_model_owner;
namespace tasks = record_function_model_tasks; namespace remote = record_function_model_browser_tasks;
namespace q = async_tasks; namespace av = async_values; namespace frames = async_frames;
fn backend(state: owner::Owner&) -> q::Work {
    // Drain the host queue, including completed synchronous siblings, just as
    // the browser/native adapters do before awaiting the selected operation.
    var selected = q::Work {}; var found = false;
    loop { let work, ok = owner::take_work(state); if !ok { break; } if work.kind == q::START { assert(!found && work.request.operation == 1); selected = work; found = true; } }
    assert(found); return selected;
}
fn response(name: const u8[:], id: i64 = 17, active: bool = false) -> u8[>..] {
    var out: u8[>..] = []; format(out, "GSX1\n", id, "\n", name.len, ":", name, "\n", active, "\n"); return out;
}
fn owner_cases() {
    var state = owner::begin(); let first = backend(state); assert(!state.has_view);
    assert(owner::complete(state, first.ticket, 200, "17")); assert(state.has_view && model::valid(state.published));
    assert(state.published.v1.id == 17 && state.published.v1.active == 0 && av::view(state.published.v2) == "Renée <&> 🦆" && av::view(state.published.v4) == "Hello 🌍");
    print("PASS flat records and UTF-8 strings survive native suspension and shared wrappers");
    var html: u8[>..] = []; model::html(html, state.published); assert(find(html, "Renée &lt;&amp;&gt; 🦆") >= 0);
    var control = state.published; control.v2 = av::text("line\r\nnul\x00 <&>"); html.clear(); model::html(html, control);
    assert(find(html, "line&#13;\nnul� &lt;&amp;&gt;") >= 0 && av::view(control.v2) == "line\r\nnul\x00 <&>");
    print("PASS native markup escapes Unicode, preserves carriage returns and displays NUL consistently without changing stored data");
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [state.published]; assert(write_file(argv[1], image.to_bytes())); }
    var corrupt = state.published; corrupt.v1.active = 2; assert(!model::valid(corrupt));
    corrupt = state.published; corrupt.v1.name.len = 257; assert(!model::valid(corrupt));
    corrupt = state.published; corrupt.v2.bytes[0] = 0xff; assert(!model::valid(corrupt));
    corrupt = state.published; corrupt.v4.bytes[255] = 1; assert(!model::valid(corrupt));
    corrupt = state.published; corrupt.v2.len = -1; assert(!model::valid(corrupt));
    print("PASS completed-state validation rejects boolean corruption, text bounds, malformed UTF-8 and noncanonical tails");
    let held = state.published; owner::stage(state, 0); owner::flush(state); let next = backend(state);
    assert(state.published == held && av::view(state.published.v2) == "Renée <&> 🦆");
    assert(!owner::complete(state, first.ticket, 200, "999")); assert(owner::complete(state, next.ticket, 200, "18"));
    assert(state.published.v1.id == 18 && state.published.v1.active == 1 && av::view(state.published.v2) == "東京 \"Goose\"" && av::view(state.published.v4) == "");
    assert(av::view(held.v2) == "Renée <&> 🦆");
    print("PASS coherent refresh owns its strings independently of retired program arenas and accepts an empty string");
    owner::stage(state, 0); owner::flush(state); let pending = backend(state); owner::dispose(state);
    assert(!owner::complete(state, pending.ticket, 200, "999"));
    print("PASS disposing a record owner cancels pending work and rejects stale completion");
}
fn continuation_cases() {
    for function in [1, 2] {
        var m = tasks::begin_function(function as i32, 17); let work, ok = q::take_work(m.scope); assert(ok);
        assert(tasks::complete(m, work.ticket, 200, "17") && m.outcome.status == q::SUCCEEDED);
        if function == 1 { let text = av::get_text(m.payloads, m.outcome.value); assert(av::view(text) == "Renée <&> 🦆"); }
        else { assert(m.outcome.value == 0); }
    }
    print("PASS async record member reads propagate string and false scalar results through dependent functions");
}
fn packet_cases() {
    for name in ["", "Renée <&> 🦆", "line\nquote\"\x00end"] {
        var m = remote::begin_function(4, 17); let work, ok = q::take_work(m.scope); assert(ok);
        assert(remote::complete(m, work.ticket, 200, response(name)) && m.outcome.status == q::SUCCEEDED);
        let h = av::member(m.payloads, m.outcome.value, 100, 1); let text = av::get_text(m.payloads, h); assert(av::view(text) == name);
        if name == "Renée <&> 🦆" { var diagnostic: u8[>..] = []; remote::render(diagnostic, m); assert(diagnostic == "{\"status\":2,\"error\":0,\"value\":{\"id\":17,\"name\":\"Renée <&> 🦆\",\"active\":false}}"); }
    }
    print("PASS generated record codec preserves empty, Unicode, delimiter, quote and NUL-containing strings");
    for body in ["", "GSX1\n17\n0:\nfalse\nextra", "GSX1\n17\n0:\n0\n", "GSX1\n+17\n0:\nfalse\n", "GSX1\n17\n00:\nfalse\n", "GSX1\n17\n2:a\nfalse\n", "GSX1\n17\n1:\xff\nfalse\n"] {
        var m = remote::begin_function(4, 17); let work, ok = q::take_work(m.scope); assert(ok);
        assert(remote::complete(m, work.ticket, 200, body)); assert(m.outcome.status == q::FAILED && m.outcome.error.kind == q::DECODE);
        assert(m.payloads.count == 0 && m.payloads.used == 0);
    }
    print("PASS malformed record packets reject before allocating payloads or publishing results");
    var oversized: u8[>..] = []; format(oversized, "GSX1\n17\n257:"); for i in 257 { oversized.push('a'); } oversized.append("\nfalse\n");
    var m = remote::begin_function(4, 17); let work, ok = q::take_work(m.scope); assert(ok); assert(remote::complete(m, work.ticket, 200, oversized)); assert(m.outcome.error.kind == q::DECODE);
    print("PASS over-capacity wire strings fail decoding instead of truncating");
}
fn capacity_cases() {
    var arena = frames::empty(); arena.scope = q::scope();
    for i in av::OBJECTS { assert(frames::text(arena, "") > 0); } assert(frames::text(arena, "") == 0 && arena.outcome.error.kind == q::CAPACITY);
    print("PASS bounded owned payload admission fails closed without overwriting live values");
    arena = frames::empty(); arena.scope = q::scope(); var bytes: u8[>..] = []; for i in 256 { bytes.push('x'); }
    for i in av::BYTES / 256 { assert(frames::text(arena, bytes) > 0); } assert(frames::text(arena, "x") == 0 && arena.outcome.error.kind == q::CAPACITY);
    print("PASS byte-arena admission remains bounded independently of object slots");
    for invalid in ["\x80", "\xc0\x80", "\xed\xa0\x80", "\xf4\x90\x80\x80", "\xe2\x82"] { assert(!av::utf8(invalid)); }
    bytes.clear(); for i in 64 { bytes.append("🦆"); } assert(bytes.len == 256); let edge = av::text(bytes); assert(av::valid(edge));
    print("PASS UTF-8 validation rejects overlong, surrogate, out-of-range and truncated sequences while accepting the 256-byte boundary");
}

fn main() { owner_cases(); continuation_cases(); packet_cases(); capacity_cases(); }
