namespace profiles;

struct Profile { label: u8[..16], count: i64 }
fn make(value: i64) -> Profile { return Profile { label: "π 🪿", count: value }; }
