import std;

fn required_value(configured: i64) -> i64 {
    guard configured > 0 else { return 0, false from load; }
    return configured;
}

fn scale(configured: i64) -> i64 {
    return required_value(configured) * 2;
}

fn load(configured: i64) -> i64, bool {
    return scale(configured), true;
}

fn main() {
    let value, ok = load(12);
    print(value, " ", ok);
    let fallback, found = load(0);
    print(fallback, " ", found);
}
