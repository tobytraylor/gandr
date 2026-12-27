import enum_record_bridge from "./enum_record_bridge";

extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> enum_record_bridge::Profile {
    let first = await fetchNumber(id);
    let flat = enum_record_bridge::makeProfile(first);
    let wrapped = enum_record_bridge::wrap(flat);
    let second = await fetchNumber(id + 1);
    let checked = enum_record_bridge::identity(flat);
    let changed = enum_record_bridge::bumpWrapped(wrapped, second + checked.count);
    return enum_record_bridge::identity(changed.profile);
}

async fn Stress(id: i64) -> i64 {
    let value = await fetchNumber(id);
    let profile = enum_record_bridge::StressProfile {
        mode: enum_record_bridge::Mode.cold,
        f0: "π",
        label: "🪿",
        count: value,
    };
    return enum_record_bridge::stress(profile);
}
