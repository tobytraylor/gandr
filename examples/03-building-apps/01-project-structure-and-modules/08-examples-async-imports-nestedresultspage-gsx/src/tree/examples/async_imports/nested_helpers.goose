namespace nested_helpers;

struct Inner { count: i64, label: u8[..16] }
struct Outer { inner: Inner, active: bool }

// Deliberately colliding text-field names exercise nested imported-field paths.
struct StressInner { count: i64, label: u8[..16], label_text: u8[..16] }
struct StressOuter { inner: StressInner, inner_label: u8[..16], active: bool }

fn score(value: Outer) -> i64 {
    var bonus = 0;
    if value.active { bonus = value.inner.label.len; }
    return value.inner.count + bonus;
}

fn stressScore(value: StressOuter) -> i64 {
    var bonus = 0;
    if value.active { bonus = value.inner.label.len + value.inner.label_text.len + value.inner_label.len; }
    return value.inner.count + bonus;
}
