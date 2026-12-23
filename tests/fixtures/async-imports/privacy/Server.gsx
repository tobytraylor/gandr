import secret from "./secret";

server async fn public(value: i64) -> i64 { return secret::hidden(value); }
