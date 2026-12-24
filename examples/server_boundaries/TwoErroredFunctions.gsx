// Shared async wrappers for the two independent server panels.
async fn loadLeft(input: i64) -> i64 {
    return backendNumber(input);
}

async fn loadRight(input: i64) -> i64 {
    return backendNumber(input);
}
