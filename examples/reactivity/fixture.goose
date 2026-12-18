// Native execution of the very same generated component model used by Wasm.
import std;
import os;
import solid_model from "../../build/solid_app";
fn main() {
    var state = solid_model::initial();
    let argv = args();
    for i in argv.len {
        if i == 0 { continue; }
        let event, ok = parse_int(argv[i]); assert(ok);
        solid_model::apply(state, event as i32);
    }
    var output: u8[>..] = [];
    output.append("[");
    // The generated model returns zero outside the binding table. Tests supply
    // the table size from the manifest and take that prefix.
    for i in 63 {
        if i > 0 { output.append(","); }
        format(output, solid_model::read(state, i as i32));
    }
    output.append("]"); print(output);
}
