// Shared result types are declared once, before their functions.
struct User { id: i64, name: string, active: bool }

async fn loadUser(id: i64) -> User {
    return getUser(id);
}

async fn loadName(id: i64) -> string {
    let user = getUser(id);
    print(user.name);
    return user.name;
}

async fn isActive(id: i64) -> bool {
    let user = getUser(id);
    return user.active;
}
