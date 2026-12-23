import enum_modes from "./enum_modes";

struct Profile { mode: enum_modes::Mode, label: string, count: i64 }

extern async fn fetchNumber(id: i64) -> i64;

async fn choose(id: i64) -> Profile {
    var profile = Profile {
        mode: enum_modes::Mode.cold,
        label: "π 🪿",
        count: id
    };
    let next = await fetchNumber(id);
    profile.mode = enum_modes::Mode.warm;
    profile.count = next;
    return profile;
}

async fn consume(profile: Profile) -> i64 {
    let next = await fetchNumber(profile.count);
    if profile.mode == enum_modes::Mode.warm {
        return next + profile.count;
    }
    return next;
}

async fn App(id: i64) -> Profile {
    let profile = await choose(id);
    let consumed = await consume(profile);
    return profile;
}
