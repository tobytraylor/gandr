fn Provider<format: fn(i64) -> i64>(children: Children) {
    return
    <section>{children}</section>
    ;
}

fn Consumer() from(format: fn(i64) -> i64) {
    return
    <p>{format(3)}</p>
    ;
}

fn App() {
    signal offset = 10;
    fn outer(value: i64) -> i64 { return value + 100; }
    fn inner(value: i64) -> i64 { return value + offset; }
    return (
        <main>
            <button onClick={() => offset += 1}>Offset</button>
            <Provider format={outer}>
                <Provider format={inner}>
                    <Consumer />
                </Provider>
            </Provider>
        </main>
    );
}
