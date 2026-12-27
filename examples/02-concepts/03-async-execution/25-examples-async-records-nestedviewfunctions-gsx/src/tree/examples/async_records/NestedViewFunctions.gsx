struct NestedInner { count: i64, label: string }
struct NestedOuter { inner: NestedInner, active: bool }
extern async fn lookupValue(id: i64) -> i64;
async fn getNested(id: i64) -> NestedOuter {
    let value = lookupValue(id);
    return NestedOuter {
        inner: NestedInner { count: value, label: "view 🪿" },
        active: value > 0
    };
}
async fn loadNested(id: i64) -> NestedOuter { return getNested(id); }
