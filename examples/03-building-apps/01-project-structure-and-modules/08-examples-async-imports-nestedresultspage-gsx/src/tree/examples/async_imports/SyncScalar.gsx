import sync_scalar_helpers from "./sync_scalar_helpers";

extern async fn fetchNumber(id: i64) -> i64;

fn localScore(value: i64, enabled: bool) -> i64 {
    let adjusted = sync_scalar_helpers::adjust(value);
    let inverted = sync_scalar_helpers::invert(enabled);
    if inverted {
        return adjusted + sync_scalar_helpers::adjust(sync_scalar_helpers::adjust(1));
    }
    return adjusted;
}

async fn App(id: i64) -> i64 {
    let raw = await fetchNumber(id);
    let enabled = sync_scalar_helpers::positive(raw);
    let first = localScore(raw, enabled);
    let second = localScore(raw, !enabled);
    let next = await fetchNumber(id + 1);
    return first + second + next;
}
