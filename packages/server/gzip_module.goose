// Small native route-module style ABI around goose-compress's gzip encoder.
// The host owns the input and copies gzip_output before the next call.
import std;
import compress from "./third_party/goose_compress";

namespace gc = compress;

const SLOT_COUNT: i32 = 8;
const INPUT_CAP:  i64 = 16 * 1024;
const OUTPUT_CAP: i64 = 64 * 1024;

struct Slot {
    active:     bool           = false,
    finished:   bool           = false,
    encoder:    gc::Encoder    = gc::encoder(),
    output:     u8[OUTPUT_CAP] = [0; OUTPUT_CAP],
    output_len: i64            = 0,
}

var slots:   Slot[SLOT_COUNT] = [Slot {}; SLOT_COUNT];
var scratch: u8[>..]          = [];

fn valid(slot: i32) -> bool { return slot >= 0 && slot < SLOT_COUNT; }

export fn gandr_gzip_abi() -> i64 { return 2; }
export fn gandr_gzip_slots() -> i64 { return SLOT_COUNT; }

export fn gandr_gzip_open(slot: i32, level: i32, format: i32) -> bool {
    if !valid(slot) || level < 0 || level > 9 || slots[slot].active || (format != gc::GZIP && format != gc::ZLIB) { return false; }
    gc::reset(slots[slot].encoder, format, level);
    slots[slot].output_len = 0;
    slots[slot].active = true;
    slots[slot].finished = false;
    return true;
}

export fn gandr_gzip_write(slot: i32, input: const u8[:]) -> bool {
    if !valid(slot) || !slots[slot].active || slots[slot].finished || input.len > INPUT_CAP { return false; }
    // The host has copied the previous borrowed output before starting this
    // write. Each write begins a fresh output delta; flush/finish append to it.
    slots[slot].output_len = 0;
    scratch.clear();
    gc::write(slots[slot].encoder, input, scratch);
    if slots[slot].output_len + scratch.len > OUTPUT_CAP { slots[slot].active = false; return false; }
    for b in scratch { slots[slot].output[slots[slot].output_len] = b; slots[slot].output_len += 1; }
    return true;
}

export fn gandr_gzip_flush(slot: i32) -> bool {
    if !valid(slot) || !slots[slot].active || slots[slot].finished { return false; }
    scratch.clear();
    gc::flush(slots[slot].encoder, scratch);
    if slots[slot].output_len + scratch.len > OUTPUT_CAP { slots[slot].active = false; return false; }
    for b in scratch { slots[slot].output[slots[slot].output_len] = b; slots[slot].output_len += 1; }
    return true;
}

export fn gandr_gzip_finish(slot: i32) -> bool {
    if !valid(slot) || !slots[slot].active || slots[slot].finished { return false; }
    scratch.clear();
    gc::finish(slots[slot].encoder, scratch);
    if slots[slot].output_len + scratch.len > OUTPUT_CAP { slots[slot].active = false; return false; }
    for b in scratch { slots[slot].output[slots[slot].output_len] = b; slots[slot].output_len += 1; }
    slots[slot].finished = true;
    return true;
}

export fn gandr_gzip_output(slot: i32) -> const u8[:] {
    if !valid(slot) || !slots[slot].active { return ""; }
    return slots[slot].output[..slots[slot].output_len];
}

// The host must copy gandr_gzip_output before draining it. Encoder state is
// retained, so the next write continues the same gzip member.
export fn gandr_gzip_drain(slot: i32) -> bool {
    if !valid(slot) || !slots[slot].active { return false; }
    slots[slot].output_len = 0;
    return true;
}

export fn gandr_gzip_close(slot: i32) {
    if !valid(slot) { return; }
    slots[slot].output_len = 0;
    slots[slot].active = false;
    slots[slot].finished = false;
}

fn main() {}
