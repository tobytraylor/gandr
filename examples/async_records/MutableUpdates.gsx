// B004 bounded mutable-local updates: i64 subtraction plus existing bool/text replacement.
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
    person.visits -= await fetchNumber(id);
    person.child.count -= await fetchNumber(id + 1);
    person.visits -= - 3;
    return whole.visits * 1000000 + child.count * 10000 + person.visits * 10
        + person.child.count;
}

async fn Scalar(id: i64) -> i64 {
    var value = 20;
    value -= 3;
    let immediate = value;
    value -= await fetchNumber(id);
    let awaited = value;
    value -= - 2;
    let negative = value;
    value -= value;
    return immediate * 1000000 + awaited * 1000 + negative * 10 + value;
}

async fn ScalarImplicit(id: i64) -> i64 {
    var value = 20;
    value -= fetchNumber(id);
    return value;
}

async fn LoopSubtract(id: i64) -> i64 {
    var person = await loadProfile(id);
    for i in 2 { person.visits -= await fetchNumber(id + i); }
    return person.visits;
}

async fn loadBool(id: i64) -> bool {
    let value = await fetchNumber(id);
    return value > 0;
}

async fn loadLabel(id: i64) -> string {
    let value = await fetchNumber(id);
    if value > 0 { return "awaited 🪿"; }
    return "empty";
}

async fn BoolMutation(id: i64) -> i64 {
    var person = await loadProfile(id);
    let whole = person;
    person.child.active = await loadBool(id + 1);
    if whole.child.active {
        if person.child.active { return 1000000 + 1000; }
        return 1000000;
    }
    if person.child.active { return 1000; }
    return 0;
}

async fn TextMutation(id: i64) -> i64 {
    var person = await loadProfile(id);
    let whole = person;
    person.child.label = await loadLabel(id + 1);
    return whole.child.label.len * 100 + person.child.label.len;
}

async fn Immediate(id: i64) -> i64 {
    var person = Profile {
        visits: id,
        child: Child { count: id + 1, active: true, label: "old π 🪿" },
        title: "original"
    };
    let old = person;
    person.visits -= 4;
    person.child.count -= - 2;
    return old.visits * 10000 + old.child.count * 100 + person.visits * 10
        + person.child.count;
}

async fn DivideModulo(id: i64) -> i64 {
    var value = 100;
    value /= await fetchNumber(id);
    var profile = Profile {
        visits: 1,
        child: Child { count: 23, active: true, label: "x" },
        title: "x"
    };
    profile.child.count %= await fetchNumber(id + 1);
    return value * 10 + profile.child.count;
}

async fn DivideInvalid(id: i64) -> i64 {
    var profile = Profile {
        visits: 1,
        child: Child {
            count: -9223372036854775807 - 1,
            active: true,
            label: "x"
        },
        title: "x"
    };
    profile.child.count /= await fetchNumber(id);
    return profile.child.count;
}
