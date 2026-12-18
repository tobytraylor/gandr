// This entire input is server-only. Only server async fn declarations become RPCs.
extern async fn lookupNumber(id: i64) -> i64;

fn privateScore(value: i64) -> i64 {
    return value + 8675309;
}

server async fn getScore(id: i64, multiplier: i64) -> i64 {
    let value = lookupNumber(id);
    return privateScore(value * multiplier);
}

// Public scalar echo also exercises the wire type's full signed range.
server async fn echo(id: i64) -> i64 {
    return id;
}

server async fn sumFour(a: i64, b: i64, c: i64, d: i64) -> i64 {
    return a + b + c + d;
}

// A public matching predicate with mixed scalar types.
server async fn matches(id: i64, expected: i64, includeAll: bool) -> bool {
    return includeAll || id == expected;
}

server async fn echoFlag(flag: bool) -> bool {
    return flag;
}

server async fn choose(flag: bool, yes: i64, no: i64) -> i64 {
    return flag ? yes: no;
}

// Zero-argument operations need no artificial reactive input.
fn defaultLookupId() -> i64 {
    return 7;
}

server async fn defaultNumber() -> i64 {
    return lookupNumber(defaultLookupId());
}

server async fn applicationName() -> string {
    return "Gandr";
}
