// A returning callback is a local, synchronous projection.  Its owner remains
// the parent, while the child may use the projected value in its output.
fn Formatter<format: fn(i64) -> i64>(amount: i64) {
    return <p>{format(amount)}</p>;
}

fn App() {
    signal amount = 3;
    signal offset = 10;
    fn formatAmount(value: i64) -> i64 { return value + offset; }
    return (
        <main>
            <button onClick={() => amount += 1}>Amount</button>
            <button onClick={() => offset += 1}>Offset</button>
            <Formatter amount={amount} format={formatAmount} />
        </main>
    );
}
