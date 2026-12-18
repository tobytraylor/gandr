// Explicit worker dispatch is hidden behind a start/join helper in native Goose.
import std;
import os;
import json;
import join;
import ports from "../../build/config";
import net from "../../.tools/research/goose-net";
import net.http;

struct Result { slot: i32, ok: bool, value: i64, entered_ns: i64 }

thread_fn fetch_one(slot: i32, port: i64) {
    var url: u8[>..] = [];
    format(url, "http://127.0.0.1:", port, if slot == 0 { "/api/a" } else { "/api/b" });
    var raw: u8[>..] = [];
    let status, got = http::get(url, raw);
    var result = Result { slot: slot, ok: false, value: 0, entered_ns: 0 };
    if got && status == http::Status.Ok {
        var doc:     json::Node[>..] = [];
        var scratch: u8[>..]         = [];
        let root, error = json::parse(raw, doc, scratch);
        let value, valid = json::as_i64(json::member(root, "value"));
        let entered, valid_time = json::as_i64(json::member(root, "entered_ns"));
        result.ok = root != null && valid && valid_time;
        result.value = value;
        result.entered_ns = entered;
    }
    assert(qput(result));
}

fn main() {
    let argv = args();
    var port: i64 = local_ports::PROTOTYPE;
    if argv.len > 1 {
        let value, valid = parse_int(argv[1]);
        assert(valid);
        port = value;
    }
    var pair = join::Pair {};
    join::begin(pair);
    let start = clock_ns();
    let a = thread_spawn(fetch_one, 0 as i32, port);
    let b = thread_spawn(fetch_one, 1 as i32, port);
    var times: i64[2] = [0, 0];
    for i in 2 {
        let r, arrived = qget<Result>(10000);
        assert(arrived && r.ok);
        times[r.slot] = r.entered_ns;
        assert(join::accept(pair, pair.generation, r.slot, r.ok, r.value));
    }
    assert(thread_wait(a) && thread_wait(b));
    assert(join::ready(pair) && !pair.failed && join::total(pair) == 42);
    print("{\"total\":", join::total(pair), ",\"elapsed_ms\":", (clock_ns() - start) / 1000000,
          ",\"source_start_gap_ms\":", abs(times[0] - times[1]) / 1000000, "}");
}
