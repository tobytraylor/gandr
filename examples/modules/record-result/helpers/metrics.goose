namespace metrics;

struct Summary { total: i64, positive: bool }

fn summarize(value: i64) -> Summary {
    return Summary { total: value, positive: value > 0 };
}
