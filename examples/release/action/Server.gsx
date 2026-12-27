extern async fn beforePersist(value: i64) -> i64;
extern fn persistCount(value: i64) -> i64;

server action fn saveCount(value: i64) -> i64 {
    let accepted = await beforePersist(value);
    return persistCount(accepted);
}
