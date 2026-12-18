extern async fn pause(value: i64) -> i64;

server action fn lookup(context: RequestContext, value: i64) -> i64 {
    let settled = pause(value);
    return context.user_id + settled;
}
