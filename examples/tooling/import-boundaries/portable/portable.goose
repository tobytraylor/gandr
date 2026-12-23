namespace portable;

struct Left { a: i64, b: i64, c: i64, d: i64, e: i64 }
struct Right { f: i64, g: i64, h: i64, i: i64 }
struct Wide { left: Left, right: Right }
fn make() -> Wide { return Wide { left: Left { a: 1, b: 2, c: 3, d: 4, e: 5 }, right: Right { f: 6, g: 7, h: 8, i: 9 } }; }
fn score(value: Wide) -> i64 { return value.left.a + value.left.b + value.left.c + value.left.d + value.left.e + value.right.f + value.right.g + value.right.h + value.right.i; }
fn addOne(value: i64) -> i64 { return value + 1; }
