// A small cross-target paired async resource. Host routing/cancellation stays here.
namespace tasks;
import std;

extern fn task_start(generation: i32, slot: i32, path: const u8[:]) -> bool;
extern fn task_cancel();

struct Pair<A, B> {
    generation:      i32  = 0,
    active:          bool = true,
    pending:         bool = false,
    has_value:       bool = false,
    error:           i32  = 0,
    done:            i32  = 0,
    first:           A,
    second:          B,
    incoming_first:  A,
    incoming_second: B,
}

fn empty<A, B>(a: A, b: B) -> Pair<A, B> {
    Pair<A, B> { first: a, second: b, incoming_first: a, incoming_second: b }
}

fn seed<A, B>(p: Pair<A, B>&, a: A, b: B) {
    p.first = a;
    p.second = b;
    p.has_value = true;
}

fn settled<A, B>(p: const Pair<A, B>&) -> bool { p.active && !p.pending }

fn finish<A, B>(p: Pair<A, B>&) {
    if p.done != 3 { return; }
    p.pending = false;
    if p.error == 0 {
        p.first = p.incoming_first;
        p.second = p.incoming_second;
        p.has_value = true;
    }
}

fn accepts<A, B>(p: const Pair<A, B>&, generation: i32, slot: i32) -> bool {
    if !p.active || !p.pending || generation != p.generation || slot < 0 || slot > 1 { return false; }
    let bit: i32 = if slot == 0 { 1 } else { 2 };
    return (p.done & bit) == 0;
}

fn reject<A, B>(p: Pair<A, B>&, generation: i32, slot: i32, status: i32) -> bool {
    if !accepts(p, generation, slot) { return false; }
    p.error = if status == 0 { 502 } else { status };
    p.done |= if slot == 0 { 1 } else { 2 };
    finish(p);
    return true;
}

fn first<A, B>(p: Pair<A, B>&, generation: i32, value: A) -> bool {
    if !accepts(p, generation, 0) { return false; }
    p.incoming_first = value;
    p.done |= 1;
    finish(p);
    return true;
}

fn second<A, B>(p: Pair<A, B>&, generation: i32, value: B) -> bool {
    if !accepts(p, generation, 1) { return false; }
    p.incoming_second = value;
    p.done |= 2;
    finish(p);
    return true;
}

// Decoders are compile-time function parameters. Routing and lifecycle checks
// belong to this library; application code supplies only typed schema decoders.
fn receive<A, B, DecodeA, DecodeB>(p: Pair<A, B>&, generation: i32, slot: i32,
        status: i32, key: i32, body: const u8[:]) -> bool {
    if !accepts(p, generation, slot) { return false; }
    if status != 200 { return reject(p, generation, slot, status); }
    if body.len > 16384 { return reject(p, generation, slot, 413); }
    if slot == 0 {
        let value, ok = DecodeA(body, key);
        if !ok { return reject(p, generation, slot, 422); }
        return first(p, generation, value);
    }
    let value, ok = DecodeB(body, key);
    if !ok { return reject(p, generation, slot, 422); }
    return second(p, generation, value);
}

fn load<A, B>(p: Pair<A, B>&, first_path: const u8[:], second_path: const u8[:]) -> bool {
    if !p.active || p.generation >= 1000000000 { return false; }
    // Invalidate before cancellation: even a synchronously delivered cancellation is obsolete.
    p.generation++;
    p.pending = true;
    p.done = 0;
    p.error = 0;
    task_cancel();
    let a = task_start(p.generation, 0, first_path);
    let b = task_start(p.generation, 1, second_path);
    if !a { reject(p, p.generation, 0, 503); }
    if !b { reject(p, p.generation, 1, 503); }
    return true;
}

fn dispose<A, B>(p: Pair<A, B>&) {
    if !p.active { return; }
    p.active = false;
    p.pending = false;
    task_cancel();
}
