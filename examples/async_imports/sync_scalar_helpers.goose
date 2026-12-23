namespace sync_scalar_helpers;

fn adjust(value: i64) -> i64 {
    return value * 2 + 3;
}

fn positive(value: i64) -> bool {
    return value >= 0;
}

fn invert(value: bool) -> bool {
    return !value;
}
