// Small explicit start/join state machine shared by Wasm and native Goose.
// This is deliberately not a new async language feature or reactive runtime.
namespace join;

struct Pair {
    generation: i32  = 0,
    done:       i32  = 0,
    failed:     bool = false,
    first:      i64  = 0,
    second:     i64  = 0,
}

fn begin(p: Pair&) {
    p.generation++;
    p.done = 0;
    p.failed = false;
    p.first = 0;
    p.second = 0;
}

fn accept(p: Pair&, generation: i32, slot: i32, ok: bool, value: i64) -> bool {
    if generation != p.generation || slot < 0 || slot > 1 { return false; }
    let bit: i32 = if slot == 0 { 1 } else { 2 };
    if (p.done & bit) != 0 { return false; }
    p.done |= bit;
    if !ok { p.failed = true; }
    if slot == 0 { p.first = value; } else { p.second = value; }
    return true;
}

fn ready(p: const Pair&) -> bool { p.done == 3 }
fn total(p: const Pair&) -> i64 { p.first + p.second }
