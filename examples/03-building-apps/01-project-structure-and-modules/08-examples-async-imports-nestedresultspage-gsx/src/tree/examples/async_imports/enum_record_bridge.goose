namespace enum_record_bridge;

enum Mode { cold, warm }
enum OtherMode { cold, warm }

struct Profile { mode: Mode, label: u8[..16], count: i64 }
struct Wrapper { profile: Profile, active: bool }
struct StressProfile { mode: Mode, f0: u8[..8], label: u8[..8], count: i64 }

fn makeProfile(value: i64) -> Profile {
    var label: u8[..16] = [];
    format(label, "π 🪿");
    return Profile { mode: Mode.cold, label: label, count: value };
}

fn wrap(value: Profile) -> Wrapper {
    return Wrapper { profile: value, active: true };
}

fn identity(value: Profile) -> Profile {
    return value;
}

fn bumpWrapped(value: Wrapper, delta: i64) -> Wrapper {
    return Wrapper {
        profile: Profile { mode: Mode.warm, label: value.profile.label, count: value.profile.count + delta },
        active: value.active,
    };
}

fn stress(value: StressProfile) -> i64 {
    if value.mode == Mode.cold { return value.count + value.f0.len + value.label.len; }
    return value.count;
}
