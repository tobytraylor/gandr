import sync_enum_modes from "./sync_enum_modes";

extern async fn fetchNumber(id: i64) -> i64;

fn isWarm(mode: sync_enum_modes::Mode) -> bool {
    return sync_enum_modes::isWarm(
        sync_enum_modes::flip(sync_enum_modes::flip(mode))
    );
}

fn selected(enabled: bool) -> sync_enum_modes::Mode {
    if enabled { return sync_enum_modes::Mode.warm; }
    return sync_enum_modes::Mode.cold;
}

fn baseline() -> sync_enum_modes::Mode {
    return sync_enum_modes::Mode.cold;
}

fn score(mode: sync_enum_modes::Mode) -> i64 {
    if isWarm(mode) { return sync_enum_modes::score(mode); }
    return sync_enum_modes::score(mode);
}

fn relay(reverse: bool, mode: sync_enum_modes::Mode) -> i64 {
    if reverse { return score(sync_enum_modes::Mode.cold); }
    return score(mode);
}

fn label(mode: sync_enum_modes::Mode) -> string {
    if isWarm(mode) { return "warm π"; }
    return "cold";
}

async fn Consume(mode: sync_enum_modes::Mode) -> i64 {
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
        + score(baseline()) - 10;
}
