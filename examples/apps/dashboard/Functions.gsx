// Shared async composition; each independent call becomes a browser RPC.
async fn loadPair(id: i64) -> i64 {
    let first = readValue(id);
    let second = readValue(id + 1);
    return (first + second) * 2;
}

async fn loadMetric(query: string) -> i64 {
    return metricByName(query);
}
