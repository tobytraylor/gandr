import std;
import os;
import search from "../src";

fn main() {
    let argv = args(); if argv.len < 2 { abort("query fixture needs an index path"); }
    var index: u8[>..] = []; assert(read_file(argv[1], index)); var out: u8[>..] = [];
    let needle = if argv.len > 2 { argv[2] } else { "sig" }; let count = search::query(index, needle, 8, out); print(count, "\n", out);
}
