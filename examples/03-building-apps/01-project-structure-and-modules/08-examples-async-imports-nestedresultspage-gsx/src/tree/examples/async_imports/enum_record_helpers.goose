namespace enum_record_helpers;

enum Mode { cold, warm }

struct Profile { mode: Mode, count: i64, label: u8[..16] }

fn makeProfile(value: i64) -> Profile {
    var label:u8[..16] = [];
    format(label, "π ", value);
    return Profile { mode: if value > 0 { Mode.warm } else { Mode.cold }, count: value, label: label };
}

fn bump(value: Profile) -> Profile {
    return Profile { mode: value.mode, count: value.count + 1, label: value.label };
}
