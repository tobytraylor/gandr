// Source-backed shape for the illustrative concurrent async timing card.
extern async fn fetchNumber(id: i64) -> i64;

async fn loadSummary(flags: i64) -> i64 {
    return flags * 2;
}

async fn join(user: i64, summary: i64) -> i64 {
    return user + summary;
}

async fn App(id: i64) -> i64 {
    let user = fetchNumber(id);
    let summary = loadSummary(fetchNumber(id + 1));
    return join(user, summary);
}
