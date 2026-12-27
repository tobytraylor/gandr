namespace sync_enum_modes;
enum Mode { cold, warm }
enum OtherMode { cold, warm }

fn flip(mode: Mode) -> Mode {
    if mode == Mode.warm { return Mode.cold; }
    return Mode.warm;
}
fn isWarm(mode: Mode) -> bool { return mode == Mode.warm; }
fn score(mode: Mode) -> i64 {
    if mode == Mode.warm { return 20; }
    return 10;
}
