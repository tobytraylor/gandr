namespace helpers;

fn copy(value: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.append(value);
    return result;
}

fn length(value: const u8[:]) -> i64 {
    return value.len;
}
