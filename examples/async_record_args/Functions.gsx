// Local async calls may own and forward one declared flat record.
struct Request { id: i64, name: string, active: bool }

extern async fn fetchNumber(id: i64) -> i64;

async fn echoRequest(request: Request) -> Request {
    return request;
}

async fn readRequest(request: Request) -> i64 {
    let copy = echoRequest(request);
    let value = fetchNumber(copy.id);
    return value;
}
