// B004 bounded multiplication compound updates: scalar and record i64 leaves.
extern async fn fetchNumber(id: i64) -> i64;

struct Child { count: i64, label: string }
struct Profile { visits: i64, child: Child }

async fn loadProfile(id: i64) -> Profile {
    return Profile {
        visits: id,
        child: Child { count: id + 1, label: "snapshot" }
    };
}

async fn App(id: i64) -> i64 {
    var value = 2;
    value *= await fetchNumber(id);
    let scalar = value;
    var profile = await loadProfile(id);
    let whole = profile;
    profile.child.count *= await fetchNumber(id + 1);
    return scalar * 1000 + whole.child.count * 10 + profile.child.count;
}

async fn Immediate(id: i64) -> i64 {
    var value = 3;
    value *= 4;
    let before = value;
    var profile = Profile {
        visits: id,
        child: Child { count: 2, label: "snapshot" }
    };
    profile.child.count *= 5;
    return before * 100 + profile.child.count;
}
