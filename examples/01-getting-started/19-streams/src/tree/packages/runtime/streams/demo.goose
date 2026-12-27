// Ordinary Goose composition. This exercises the library, not new GSX syntax.
import std;
import streams;

var owner = streams::Scope {};
var a = streams::Stream {}; var b = streams::Stream {};
var sampled = streams::Stream {}; var settled = streams::Stream {}; var delayed = streams::Stream {};
var latest = streams::Stream {}; var paired = streams::Stream {};
var next_a: i64 = 0; var next_b: i64 = 100;
fn drain() {
    loop {
        let e, ok = streams::take(owner); if !ok { break; }
        let label = if e.stream.slot == sampled.slot { "sample" }
            else if e.stream.slot == settled.slot { "debounce" }
            else if e.stream.slot == delayed.slot { "delay" }
            else if e.stream.slot == latest.slot { "latest" } else { "zip" };
        if e.kind == streams::ERROR { print(label, " ERROR ", e.error); }
        else if e.kind == streams::END { print(label, " complete"); }
        else if e.value.count == 1 { print(label, ": ", e.value.items[0]); }
        else { print(label, ": (", e.value.items[0], ", ", e.value.items[1], ")"); }
    }
}
export fn start() {
    if owner.owner != 0 { streams::dispose(owner); }
    owner = streams::scope(); next_a = 0; next_b = 100;
    a = streams::source(owner); b = streams::source(owner);
    let clock = streams::interval(owner, 1000);
    sampled = streams::sample(owner, a, clock);
    settled = streams::debounce(owner, a, 300);
    delayed = streams::delay(owner, a, 250, 8);
    latest = streams::combine_latest(owner, a, b);
    paired = streams::zip(owner, a, b, 4);
    streams::listen(owner, sampled); streams::listen(owner, settled); streams::listen(owner, delayed);
    streams::listen(owner, latest); streams::listen(owner, paired);
}
export fn advance(now: i64) -> bool { let ok = streams::advance(owner, now); drain(); return ok; }
export fn deadline() -> i64 { streams::deadline(owner) }
export fn send_a() -> bool { next_a++; let ok = streams::send(owner, a, next_a); drain(); return ok; }
export fn send_b() -> bool { next_b++; let ok = streams::send(owner, b, next_b); drain(); return ok; }
export fn burst_a() { for i in 3 { send_a(); } }
export fn dispose() { streams::dispose(owner); }
fn main() {}
