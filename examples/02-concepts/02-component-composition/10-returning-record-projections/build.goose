import std;
import os;
const GANDR_PROFILE: const u8[:] = "resumable";
const GANDR_ENTRY: const u8[:] = "src/tree/examples/components/ReturningRecordProjection.gsx";
fn main() {
    var out: u8[>..] = []; format(out, "profile=", GANDR_PROFILE, "\nentry=", GANDR_ENTRY, "\n");
    assert(write_file_atomic("build/gandr/build-selection", out));
}
