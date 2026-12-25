// B009 evidence: nominal enum leaves in mutable owned records use the existing
// record copy-on-write path; this adds no enum or record language surface.
import enum_modes from "./enum_modes";

struct Child { mode: enum_modes::Mode, count: i64 }
struct Profile { mode: enum_modes::Mode, child: Child, count: i64 }

extern async fn fetchNumber(id: i64) -> i64;

async fn loadMode(id: i64) -> enum_modes::Mode {
    let value = await fetchNumber(id);
    if value > 0 { return enum_modes::Mode.warm; }
    return enum_modes::Mode.cold;
}

async fn Flat(id: i64) -> i64 {
    var profile = Profile {
        mode: enum_modes::Mode.cold,
        child: Child { mode: enum_modes::Mode.cold, count: 4 },
        count: 3
    };
    let whole = profile;
    profile.mode = enum_modes::Mode.warm;
    var immediate = 0;
    if whole.mode == enum_modes::Mode.cold && profile.mode == enum_modes::Mode.warm {
        immediate = 100;
    }
    profile.mode = await loadMode(id);
    if profile.mode == enum_modes::Mode.warm { return immediate + 11; }
    return immediate;
}

async fn Nested(id: i64) -> i64 {
    var profile = Profile {
        mode: enum_modes::Mode.cold,
        child: Child { mode: enum_modes::Mode.cold, count: 4 },
        count: 3
    };
    let whole = profile;
    let child = profile.child;
    profile.child.mode = enum_modes::Mode.warm;
    var immediate = 0;
    if whole.child.mode == enum_modes::Mode.cold && child.mode == enum_modes::Mode.cold
        && profile.child.mode == enum_modes::Mode.warm { immediate = 200; }
    profile.child.mode = await loadMode(id);
    if profile.child.mode == enum_modes::Mode.warm { return immediate + 12; }
    return immediate;
}

async fn Loop(id: i64) -> i64 {
    var profile = Profile {
        mode: enum_modes::Mode.cold,
        child: Child { mode: enum_modes::Mode.cold, count: 4 },
        count: 3
    };
    for i in 2 {
        profile.child.mode = enum_modes::Mode.warm;
        profile.child.mode = enum_modes::Mode.cold;
    }
    profile.mode = await loadMode(id);
    if profile.mode == enum_modes::Mode.warm && profile.child.mode == enum_modes::Mode.cold {
        return 300;
    }
    return 0;
}

async fn Echo(mode: enum_modes::Mode) -> enum_modes::Mode {
    var current = enum_modes::Mode.cold;
    current = mode;
    return current;
}

async fn App(id: i64) -> i64 {
    let flat = await Flat(id);
    let nested = await Nested(id);
    let looped = await Loop(id);
    return flat + nested + looped;
}
