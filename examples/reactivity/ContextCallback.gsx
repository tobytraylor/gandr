// A typed callback can be inherited through output ancestry without escaping its owner.
fn Provider<onSelect: fn(i64)>(children: Children) {
    return
    <section>{children}</section>
    ;
}

fn Consumer() from(onSelect: fn(i64)) {
    return
    <button onClick={() => onSelect(5)}>Select</button>
    ;
}

fn App() {
    signal total = 0;
    fn select(value: i64) { total += value; }
    return <>
        <p>Total: {total}</p>
        <Provider onSelect={select}>
            <Consumer />
        </Provider>
    </>;
}
