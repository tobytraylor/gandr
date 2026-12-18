struct User { name: string, active: bool }
extern async fn readNumber(input: i64) -> i64;
async fn loadUser(input: i64) -> User {
    let n = readNumber(input);
    return User { name: "東京", active: n > 0 };
}
async fn loadText(input: i64) -> string {
    let n = readNumber(input);
    if n > 0 { return "ready 🦆"; }
    return "zero";
}
