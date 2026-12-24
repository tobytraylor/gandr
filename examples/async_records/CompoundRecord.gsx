// Compound i64 record-field updates use the same owned copy-on-write records
// as ordinary field replacement.  The immutable snapshots must retain their
// original roots while each awaited update replaces the live root.
extern async fn fetchNumber(id: i64) -> i64;

struct Child { count: i64, active: bool, label: string }
struct Profile { visits: i64, child: Child, title: string }

async fn loadProfile(id: i64) -> Profile {
    return Profile {
        visits: id,
        child: Child { count: id + 1, active: true, label: "old π 🪿" },
        title: "original"
    };
}

async fn App(id: i64) -> i64 {
    var person = await loadProfile(id);
    let whole = person;
    let child = person.child;
    let scalar = person.visits;
    person.visits += await fetchNumber(id);
    person.child.count += await fetchNumber(id + 1);
    person.visits += await fetchNumber(id + 2);
    return whole.visits * 1000000 + child.count * 10000 + scalar * 1000 + person.visits
        * 10 + person.child.count;
}

async fn Repeat(id: i64) -> i64 {
    var person = await loadProfile(id);
    for i in 2 { person.visits += await fetchNumber(id + i); }
    return person.visits;
}

async fn Snapshot(id: i64) -> i64 {
    var person = await loadProfile(id);
    let old = person;
    let old_child = person.child;
    person.child.count += await fetchNumber(id);
    return old.visits * 10000 + old_child.count * 100 + person.child.count;
}

async fn Immediate(id: i64) -> i64 {
    var person = await loadProfile(id);
    let old = person;
    person.visits += 4;
    person.child.count += - 2;
    return old.visits * 10000 + old.child.count * 100 + person.visits * 10
        + person.child.count;
}
