import std;
import os;
import solid_model;

fn main() {
    let argv = args();
    var state = solid_model::initial();
    solid_model::apply(state, 0);
    var out: u8[>..] = [];
    solid_model::html(out, state);
    assert(write_file(argv[1], out));
    print(solid_model::read(state, 0));
}
