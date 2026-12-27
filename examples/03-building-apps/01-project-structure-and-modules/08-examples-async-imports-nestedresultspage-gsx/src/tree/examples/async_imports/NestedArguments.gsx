import nested_helpers from "./nested_helpers";

extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let first = await fetchNumber(id);
    let value = nested_helpers::Outer {
        inner: nested_helpers::Inner { count: first, label: "π 🪿" },
        active: first > 0,
    };
    let stress_value = nested_helpers::StressOuter {
        inner: nested_helpers::StressInner { count: first, label: "π", label_text: "🪿" },
        inner_label: "x",
        active: first > 0,
    };
    let second = await fetchNumber(id + 1);
    let before = nested_helpers::score(value);
    let after = nested_helpers::score(value);
    let stress = nested_helpers::stressScore(stress_value);
    return before + after + second + stress;
}
