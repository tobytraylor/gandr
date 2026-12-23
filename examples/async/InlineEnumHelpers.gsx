import sync_enum_modes from "../async_imports/sync_enum_modes";

enum Mode { cold, warm }
enum OtherMode { cold, warm }

extern async fn fetchNumber(id: i64) -> i64;
fn isWarm(mode: Mode) -> bool { return mode == Mode.warm; }
fn selected(enabled: bool) -> Mode {
    if enabled { return Mode.warm; }
    return Mode.cold;
}
fn baseline() -> Mode { return Mode.cold; }
fn score(mode: Mode) -> i64 {
    if isWarm(mode) { return 20; }
    return 10;
}
fn relay(reverse: bool, mode: Mode) -> i64 {
    if reverse { return score(Mode.cold); }
    return score(mode);
}
fn label(mode: Mode) -> string {
    if isWarm(mode) { return "warm π"; }
    return "cold";
}
fn mix(mode: Mode, foreign: sync_enum_modes::Mode) -> i64 {
    if isWarm(mode) { return sync_enum_modes::score(foreign); }
    return 0;
}
async fn Consume(mode: Mode) -> i64 {
    let value = await fetchNumber(1);
    return score(mode) + value;
}
async fn App(id: i64) -> i64 {
    let first = await fetchNumber(id);
    let mode = selected(first > 0);
    let before = relay(false, mode);
    let next = await fetchNumber(id + 1);
    let description = label(mode);
    return before + relay(false, mode) + relay(true, mode) + next + description.len
        + score(baseline()) - 10 + mix(mode, sync_enum_modes::Mode.warm);
}
