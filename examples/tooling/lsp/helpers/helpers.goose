namespace helpers;

fn adjust(value: i64) -> i64 {
    return value + 1;
}

struct Profile { count: i64, label: u8[..16] }

enum Mode { cold, warm }
