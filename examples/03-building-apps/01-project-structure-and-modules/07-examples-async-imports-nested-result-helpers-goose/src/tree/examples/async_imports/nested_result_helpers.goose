namespace nested_result_helpers;

struct Inner { count: i64, label: u8[..16] }
struct Outer { inner: Inner, active: bool }

fn makeOuter(value: i64) -> Outer {
    return Outer {
        inner: Inner { count: value, label: "π 🪿" },
        active: value > 0
    };
}

fn score(value: Outer) -> i64 {
    var bonus = 0;
    if value.active { bonus = value.inner.label.len; }
    return value.inner.count + bonus;
}
