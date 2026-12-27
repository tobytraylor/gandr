namespace typed_signal_helpers;
import std;

enum Mode { cold, warm }
enum OtherMode { cold, warm }
struct Profile { active: bool }
struct OtherProfile { active: bool }

fn label(mode: Mode) -> u8[>..] {
    var result: u8[>..] = [];
    result.append(if mode == Mode.warm { "warm" } else { "cold" });
    return result;
}
