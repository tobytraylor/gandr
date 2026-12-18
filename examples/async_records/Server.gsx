// Native-only backend capability; public results use the shared User definition.
extern async fn lookupNumber(id: i64) -> i64;

server async fn getUser(id: i64) -> User {
    let value = lookupNumber(id);
    return User {
        id: value,
        name: id == 17 ? "Renée <&> 🦆": "東京 \"Goose\"",
        active: id >= 18,
    };
}

server async fn greeting(id: i64) -> string {
    return id == 17 ? "Hello 🌍": "";
}
