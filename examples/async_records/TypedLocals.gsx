/* Explicit types share the inferred model; comments are code trivia. */
extern async fn fetchNumber(id: i64) -> i64;

enum Mode { cold, warm }
enum OtherMode { cold, warm }
struct Profile { count: i64, label: string, active: bool }
struct OtherProfile { count: i64, label: string, active: bool }

fn doubled(value: i64) -> i64 {
    let factor: i64 = 2;
    let scaled: i64 = value * factor;
    return scaled;
}

async fn loadProfile(id: i64) -> Profile {
    let count: i64 = await fetchNumber(id);
    return Profile { count: count, label: "π", active: count > 0 };
}

async fn App(id: i64) -> i64 {
    var profile: Profile = await loadProfile(id);
    let old: Profile = profile;
    var count: i64 = profile.count;
    var label: string = profile.label;
    let mode: Mode = Mode.warm;
    let enabled: bool = profile.active;
    let request: i64 = fetchNumber(id + 1);
    let increment: i64 = await request;
    count += increment;
    profile.count = count;
    label = "updated 🪿";
    return doubled(count) + old.count + label.len
        +(enabled && mode == Mode.warm ? 1000: 0);
}
