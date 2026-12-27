import std;
import os;

// Goose-owned application build entry for the minimal Gandr starter.
const GANDR_PROFILE: const u8[:] = "resumable";
const GANDR_ENTRY:   const u8[:] = "src/App.gsx";

fn main() {
    var output: u8[>..] = [];
    format(output, "profile=", GANDR_PROFILE, "\nentry=", GANDR_ENTRY, "\n");
    assert(write_file_atomic("build/gandr/build-selection", output));
}
