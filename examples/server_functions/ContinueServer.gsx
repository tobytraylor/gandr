// Public server function counterpart to the continuation action fixture.
extern async fn lookupNumber(id: i64) -> i64;

server async fn runContinuation(value: i64) -> i64 {
    let before = await lookupNumber(value);
    let second = lookupNumber(value + 1);
    var index = 0;
    while index < value {
        index += 1;
    }
    let after = await second;
    return before + index + after;
}
