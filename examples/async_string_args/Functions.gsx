// Bounded string arguments reuse the existing async value payload arena.
extern async fn fetchNumber(id: i64) -> i64;

async fn confirm(query: string) -> string {
    let length = query.len;
    let first = fetchNumber(length);
    let second = fetchNumber(length + 1);
    if length > 0 {
        let total = first + second;
        return query;
    }
    let total = first + second;
    return query;
}
