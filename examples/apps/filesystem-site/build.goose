// Selection consumed by the external filesystem-site builder.
import std;
import os;
fn main() {
    var selection: u8[>..] = [];
    selection.append("profile=filesystem-site\nroutes=routes\nshared=components.gsx\n");
    assert(write_file_atomic("build/gandr/build-selection", selection));
}
