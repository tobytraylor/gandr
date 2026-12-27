// A bounded saved loop keeps its index in the generated async frame.
// Iteration-owned requests settle before their frame slots are reused.
extern async fn fetchNumber(id: i64) -> i64;

async fn loopBody(id: i64) -> i64 {
    for i in id // ".." is comment text, not a range
    {
        if i == 0 { continue; }
        if i == 20 { break; }
        let value = fetchNumber(id + i);
        // This intentionally does not await `value`: the loop must drain
        // each iteration-owned task before reusing its frame slots.
    }
    return id;
}

async fn rangeBody(id: i64) -> i64 {
    for i in -2..3 {
        let value = await fetchNumber(id + i);
    }
    return id;
}

async fn emptyRange(id: i64) -> i64 {
    for i in 5..5 { let value = fetchNumber(id + i); }
    return id;
}

async fn reverseRange(id: i64) -> i64 {
    for i in 5..2 { let value = fetchNumber(id + i); }
    return id;
}

async fn rangeUnused(id: i64) -> i64 {
    for i in -2..3 {
        let value = fetchNumber(id + i);
    }
    return id;
}

async fn App(id: i64) -> i64 { return loopBody(id); }

async fn plainCount(id: i64) -> i64 {
    for i in id {
        let value = fetchNumber(id + i);
    }
    return id;
}

async fn nestedBody(id: i64) -> i64 {
    for i in 2 {
        for j in 3 {
            if j == 0 { continue; }
            if j == 2 { break; }
            let value = fetchNumber(id + i * 10 + j);
        }
    }
    return id;
}

async fn accumulate(id: i64) -> i64 {
    var total = 0;
    for i in id {
        let value = await fetchNumber(id + i);
        total += value;
    }
    return total;
}

async fn accumulatorSnapshot(id: i64) -> i64 {
    var total = 0;
    let saved = total;
    var other = 1;
    let value = await fetchNumber(id);
    total += value;
    other += value;
    return saved + total + other;
}

async fn returnFromLoop(id: i64) -> i64 {
    for i in 3 {
        let value = await fetchNumber(id + i);
        if i == 1 { return value; }
    }
    return id;
}

async fn returnWithUnusedWork(id: i64) -> i64 {
    for i in 3 {
        let value = fetchNumber(id + i);
        if i == 1 { return id; }
    }
    return id;
}

async fn returnFromEmptyLoop(id: i64) -> i64 {
    for i in 0 { if i == 0 { return i; } }
    return id;
}

async fn unconditionalLoopReturn(id: i64) -> i64 {
    for i in 2 { return id; }
    return -1;
}

async fn nestedLoopReturn(id: i64) -> i64 {
    for i in 2 {
        for j in 2 {
            let value = await fetchNumber(id + i * 10 + j);
            if j == 1 { return value; }
        }
    }
    return -1;
}
