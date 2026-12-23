namespace helpers;

enum Mode { cold, warm }

struct Summary { total: i64, ok: bool, label: u8[..16] }

fn adjust(value: i64) -> i64 {
    return value * 2 + 3;
}

fn summarize(value: i64) -> Summary {
    var label: u8[..16] = [];
    format(label, "π 🪿 v", value);
    return Summary { total: adjust(value), ok: value >= 0, label: label };
}

fn copySummary(value: Summary) -> Summary {
    return value;
}

fn modeScore(mode: Mode) -> i64 {
    return if mode == Mode.warm { 1 } else { 0 };
}

fn nextMode(mode: Mode) -> Mode {
    return if mode == Mode.warm { Mode.cold } else { Mode.warm };
}

fn modeFor(value: i64) -> Mode {
    return if value >= 0 { Mode.warm } else { Mode.cold };
}

fn positive(value: i64) -> bool {
    return value >= 0;
}

fn invert(value: bool) -> bool {
    return !value;
}

fn label(value: i64) -> u8[>..] {
    var text: u8[>..] = [];
    format(text, "π 🪿 value=", value);
    return text;
}
