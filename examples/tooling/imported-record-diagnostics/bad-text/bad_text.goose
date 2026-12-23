namespace bad_text;

struct Profile { label: u8[16] }
fn make(value: i64) -> Profile { return Profile { label: "abcdefghijklmnop" }; }
