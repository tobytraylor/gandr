struct Request { id: i64, name: string, active: bool }

extern async fn fetchNumber(id: i64) -> i64;

async fn readRequest(request: Request, a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64) -> string {
    let value = fetchNumber(request.id);
    if value + a + b + c + d + e + f + g > 0 && request.active { return request.name; }
    return "invalid";
}

async fn App(id: i64) -> string {
    let request = Request { id: id + 1, name: "π 🪿", active: true };
    return readRequest(request, 1, 2, 3, 4, 5, 6, 7);
}
