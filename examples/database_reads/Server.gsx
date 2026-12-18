extern async fn selectUser(id: i64) -> User;

server async fn loadUser(id: i64) -> User {
    return selectUser(id);
}
