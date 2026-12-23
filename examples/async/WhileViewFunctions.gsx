// Two independent async signals deliberately spend CPU turns before their
// external request. The async-view compiler owns their continuation state;
// this source does not add a JavaScript scheduler or a host-side model.
extern async fn fetchNumber(id: i64) -> i64;

async fn loadLeft(id: i64) -> i64 {
    var index = 0;
    while index < id {
        index += 1;
    }
    let remote = fetchNumber(id);
    return index + remote;
}

async fn loadRight(id: i64) -> i64 {
    var index = 0;
    while index < id * 2 {
        index += 1;
    }
    let remote = fetchNumber(id + 1);
    return index + remote;
}
