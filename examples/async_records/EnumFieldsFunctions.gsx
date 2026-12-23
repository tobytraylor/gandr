import enum_modes from "./enum_modes";

struct Detail { mode: enum_modes::Mode, label: string }
struct Profile { mode: enum_modes::Mode, label: string, count: i64, detail: Detail }

extern async fn fetchNumber(id: i64) -> i64;

async fn loadProfile(id: i64) -> Profile {
    var profile = Profile {
        mode: enum_modes::Mode.cold,
        label: "π 🪿",
        count: id,
        detail: Detail { mode: enum_modes::Mode.cold, label: "π 🪿" }
    };
    let next = await fetchNumber(id);
    if id > 0 { profile.mode = enum_modes::Mode.warm; }
    if id > 0 { profile.detail.mode = enum_modes::Mode.warm; }
    profile.count = next;
    return profile;
}
