extern async fn pause(value: i64) -> i64;
server async fn loadUser(context: RequestContext, value: i64) -> i64 {
    let settled = pause(value);
    if context.authenticated { return context.user_id + settled; }
    return 0;
}
server async fn wrappedRead(value: i64) -> i64 { return loadUser(value); }
