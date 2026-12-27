import std;
import os;

fn main() {
    var selection: u8[>..] = [];
    selection.append("profile=filesystem-site\nroutes=routes\nshared=components.gsx\n");
    for path in ["/about", "/counter"] {
        format(selection, "prerender=", path, "\n");
    }
    assert(write_file_atomic("build/gandr/build-selection", selection));
}
