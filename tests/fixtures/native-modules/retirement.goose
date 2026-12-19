// Exercise the actual ABI2 loader past capacity, including rejected candidates.
import std;
import os;
import module_loader from "../../../packages/server/development/modules";
fn main() {
    let argv = args(); assert(argv.len == 4); let schema, ok = parse_int(argv[3]); assert(ok);
    var expected: u8[>..] = [];
    for i in 22 {
        let slot = module_loader::load(str(argv[1], "/", i, ".so"), argv[2], schema);
        assert(slot == (if i < 16 { (i + 1) as i32 } else { 16 }));
        assert(module_loader::prepare(slot, "/")); var bytes: u8[>..] = []; assert(module_loader::bytes(slot, 0, bytes));
        if i == 0 { expected.append(bytes); } else { assert(bytes == expected); }
    }
    assert(module_loader::load(str(argv[1], "/23.so"), argv[2], schema ^ 1) < 0);
    let retained = module_loader::load(str(argv[1], "/21.so"), argv[2], schema); assert(retained == 16);
    assert(module_loader::prepare(retained, "/")); var final: u8[>..] = []; assert(module_loader::bytes(retained, 0, final)); assert(final == expected);
    assert(module_loader::load(str(argv[1], "/0.so"), argv[2], schema) == 1);
    module_loader::shutdown(); print("PASS22generations: bounded16runtime cache, LIFO retirement, rejected candidate and retained reuse");
}
