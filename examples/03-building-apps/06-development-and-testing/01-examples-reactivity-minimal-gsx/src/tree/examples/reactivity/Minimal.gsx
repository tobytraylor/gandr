// Signal-native declarations, bare reads and compiler-lowered writes.
fn Counter(start: i64) {
    signal count = untrack(start);
    signal doubled = count * 2;

    return (
        <button
            onClick={() => count++}
        >
            Count: {count} · Doubled: {doubled}
        </button>
    );
}

fn App() {
    return (
        <Counter start={2} />
    );
}
