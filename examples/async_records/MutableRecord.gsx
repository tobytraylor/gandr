struct Profile { name: string, score: i64 }
async fn load() -> Profile { return Profile { name: "old", score: 1 }; }
async fn App(id: i64) -> i64 {
    var person = await load();
    person.score = id;
    return person.score;
}
async fn Snapshot(id: i64) -> i64 {
    var person = await load();
    let old = person;
    person.score = id;
    return old.score;
}
async fn TextMutation(id: i64) -> string {
    var person = await load();
    person.name = "new";
    return person.name;
}
async fn Exhaust(id: i64) -> i64 {
    var person = await load();
    for i in 0..70 { person.score = i; }
    return person.score;
}
extern async fn fetchNumber(id: i64) -> i64;
async fn AwaitField(id: i64) -> i64 {
    var person = await load();
    let old = person;
    person.score = await fetchNumber(id);
    return old.score + person.score;
}
async fn AwaitText(id: i64) -> i64 {
    var person = await load();
    let next = await fetchNumber(id);
    person.name = "new";
    return next + person.score;
}
struct Inner { score: i64 }
struct NestedProfile { inner: Inner }
async fn loadNested() -> NestedProfile {
    return NestedProfile { inner: Inner { score: 1 } };
}
async fn NestedMutation(id: i64) -> i64 {
    var person = await loadNested();
    let old = person;
    person.inner.score = id;
    return old.inner.score + person.inner.score;
}
