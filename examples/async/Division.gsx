// Checked integer division and remainder in the bounded async profile.
extern async fn fetchNumber(id: i64) -> i64;

async fn Quotient(a: i64, b: i64) -> i64 { return a / b; }
async fn Remainder(a: i64, b: i64) -> i64 { return a % b; }
async fn Skip(a: i64, b: i64) -> bool { return b == 0 || a / b > 0; }

async fn Awaited(id: i64, divisor: i64) -> i64 {
    let first = fetchNumber(id);
    let held = fetchNumber(id + 1);
    let value = await first;
    return value / divisor;
}

async fn App(id: i64) -> i64 {
    if id == 0 { return Quotient(9, 2); }
    if id == 1 { return Remainder(9, 4); }
    if id == 2 { if Skip(1, 0) { return 1; } return 0; }
    if id == 3 { return Quotient(1, 0); }
    if id == 4 { return Remainder(1, 0); }
    if id == 5 { return Quotient(-9223372036854775807 - 1, -1); }
    if id == 6 { return Remainder(-9223372036854775807 - 1, -1); }
    if id == 7 { return Awaited(41, 2); }
    return Awaited(41, 0);
}
