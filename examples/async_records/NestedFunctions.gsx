// Standalone bounded nested result: one declared child record and eight-leaf
// payload limits remain enforced by the async compiler.
struct Inner { count: i64, label: string }
struct Outer { inner: Inner, active: bool }

extern async fn fetchValue(id: i64) -> i64;

async fn App(id: i64) -> Outer {
    let value = fetchValue(id);
    return Outer {
        inner: Inner { count: value, label: value > 0 ? "nested 🪿" : "empty" },
        active: value > 0,
    };
}
