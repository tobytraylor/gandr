import helpers from "./helpers";

extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let raw = await fetchNumber(id);
    let adjusted = helpers::adjust(raw);
    return adjusted;
}

async fn snapshotLabel(id: i64) -> string {
    let raw = await fetchNumber(id);
    let text = helpers::label(raw);
    let snapshot = text;
    let next = await fetchNumber(id + 1);
    return snapshot;
}

async fn loadSummary(id: i64) -> helpers::Summary {
    let raw = await fetchNumber(id);
    let saved = helpers::summarize(raw);
    let next = await fetchNumber(id + 1);
    return helpers::copySummary(saved);
}

async fn modePath(id: i64) -> i64 {
    let raw = await fetchNumber(id);
    let mode = helpers::modeFor(raw);
    return helpers::modeScore(mode);
}

async fn isPositive(id: i64) -> bool {
    let raw = await fetchNumber(id);
    return helpers::invert(helpers::positive(raw));
}
