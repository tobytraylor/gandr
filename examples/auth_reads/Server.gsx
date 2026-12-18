extern async fn pause(value: i64) -> i64;

server async fn currentUser(context: RequestContext) -> i64 {
    return context.user_id;
}

server async fn loadViewer(context: RequestContext, value: i64) -> i64 {
    let settled = pause(value);
    if context.authenticated { return context.user_id + settled; }
    return 0;
}

server async fn wrappedViewer(value: i64) -> i64 {
    return loadViewer(value);
}
