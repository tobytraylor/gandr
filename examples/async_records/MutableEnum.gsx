// B009: nominal fieldless enum locals retain their ordinal type through
// replacement and suspension.  Compound enum updates remain unsupported.
import enum_modes from "./enum_modes";

extern async fn fetchNumber(id: i64) -> i64;

async fn loadMode(id: i64) -> enum_modes::Mode {
    let value = await fetchNumber(id);
    if value > 0 { return enum_modes::Mode.warm; }
    return enum_modes::Mode.cold;
}

async fn App(id: i64) -> enum_modes::Mode {
    var mode = enum_modes::Mode.cold;
    let initial = mode;
    mode = enum_modes::Mode.warm;
    let beforeAwait = mode;
    mode = await loadMode(id);
    let afterAwait = mode;
    if initial == enum_modes::Mode.cold && beforeAwait == enum_modes::Mode.warm {
        return afterAwait;
    }
    return enum_modes::Mode.cold;
}

async fn Immediate(id: i64) -> enum_modes::Mode {
    var mode = enum_modes::Mode.cold;
    mode = enum_modes::Mode.warm;
    return mode;
}

async fn Loop(id: i64) -> enum_modes::Mode {
    var mode = enum_modes::Mode.cold;
    for i in 2 {
        mode = enum_modes::Mode.warm;
        mode = enum_modes::Mode.cold;
    }
    return mode;
}

async fn Echo(mode: enum_modes::Mode) -> enum_modes::Mode {
    var current = enum_modes::Mode.cold;
    current = mode;
    return current;
}
