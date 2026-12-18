// A shared helper can call the server function using ordinary async composition.
async fn loadScore(id: i64, multiplier: i64) -> i64 {
    return getScore(id, multiplier);
}

fn product(a: i64, b: i64) -> i64 {
    return a * b;
}

fn both(a: bool, b: bool) -> bool {
    return a && b;
}

async fn loadApplicationName() -> string {
    return applicationName();
}
