// The backend adapter still takes its real key; callers need no dummy parameter.
extern async fn fetchNumber(id: i64) -> i64;

fn defaultId() -> i64 {
    return 7;
}

async fn fetchDefaults() -> i64 {
    let first = fetchNumber(defaultId());
    let second = fetchNumber(defaultId() + 1);
    return first + second;
}

async fn disabledByDefault() -> bool {
    return false;
}

async fn applicationName() -> string {
    return "Gandr";
}

// The standalone diagnostic host keeps its existing one-integer entry ABI.
async fn App(id: i64) -> i64 {
    let defaults = fetchDefaults();
    let extra = fetchNumber(id);
    return defaults + extra;
}
