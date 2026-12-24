// Server-only implementation used by both independent panels.
extern async fn lookupNumber(id: i64) -> i64;

server async fn backendNumber(id: i64) -> i64 {
    return lookupNumber(id);
}
