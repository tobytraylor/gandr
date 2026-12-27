extern async fn fetchNumber(id: i64) -> i64;

fn displayName(known: bool, name: string) -> string {
    let fallback = "Guest";
    if known {
        let selected = name;
        return selected;
    } else {
        return fallback;
    }
}

fn preserveName(name: string) -> string {
    return displayName(true, name);
}

async fn fetchName(id: i64) -> string {
    let number = fetchNumber(id);
    return displayName(number > 0, "Ada");
}

async fn loadName(id: i64) -> string {
    return preserveName(fetchName(id));
}
