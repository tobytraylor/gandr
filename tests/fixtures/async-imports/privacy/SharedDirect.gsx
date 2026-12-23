import secret from "./secret";

async fn load(value: i64) -> i64 { return secret::hidden(value); }
