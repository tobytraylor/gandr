namespace summaries;

struct Summary { total: i64, positive: bool }
enum Locale { en, fr }

fn make(value: i64) -> Summary {
    return Summary { total: value, positive: value > 0 };
}

fn summarize(value: Summary) -> Summary {
    return Summary { total: value.total + 1, positive: value.positive };
}

fn total(value: Summary) -> i64 {
    return value.total;
}

fn decorate(value: Summary, enabled: bool, locale: Locale, label: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if enabled && locale == Locale.fr { out.append(label); }
    else { out.append("summary"); }
    return out;
}
