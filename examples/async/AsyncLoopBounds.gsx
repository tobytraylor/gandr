// B004 proof source: async count/range bounds are ordinary async expressions.
// The bound requests must settle before iteration starts; each body request
// then suspends independently while the loop-local index and accumulator live.
extern async fn bound(id: i64) -> i64;
extern async fn read(id: i64) -> i64;
extern async fn flag(id: i64) -> bool;
struct Limits { start: i64, end: i64 }

async fn countBound(id: i64) -> i64 {
    var total = 0;
    for i in bound(id) {
        let value = await read(id * 100 + i);
        total += value;
    }
    return total;
}

async fn rangeBound(id: i64) -> i64 {
    var total = 0;
    // Named immutable calls are retained as pending loop-bound expressions.
    let start = bound(id);
    let end = bound(id + 1);
    for i in start..end {
        let value = await read(id * 100 + i);
        total += value;
    }
    return total;
}

async fn directRange(id: i64) -> i64 {
    var total = 0;
    for i in bound(id)..(bound(id + 1) + 1) {
        let value = await read(id * 100 + i);
        total += value;
    }
    return total;
}

async fn memberRange(id: i64) -> i64 {
    var limits = Limits { start: 0, end: 0 };
    limits.start = await bound(id);
    limits.end = await bound(id + 1);
    var total = 0;
    for i in limits.start..limits.end {
        let value = await read(id * 100 + i);
        total += value;
    }
    return total;
}

async fn countMutableLimit(id: i64) -> i64 {
    var remaining = 3;
    var total = 0;
    for i in remaining {
        let value = await read(id * 100 + i);
        total += value;
        remaining = 0;
    }
    return total;
}

async fn rangeMutableLimit(id: i64) -> i64 {
    var start = 1;
    var end = 3;
    var total = 0;
    for i in start..end {
        let value = await read(id * 100 + i);
        total += value;
        end = 1;
    }
    return total;
}

async fn App(id: i64) -> i64 {
    if id == 0 { return countBound(id); }
    if id == 1 { return rangeBound(id); }
    if id == 2 { return countBound(id); }
    if id == 3 { return countBound(id); }
    if id == 4 { return rangeBound(id); }
    if id == 6 { return directRange(id); }
    if id == 7 { return memberRange(id); }
    if id == 8 { return countMutableLimit(id); }
    if id == 9 { return rangeMutableLimit(id); }
    return rangeBound(id);
}
