// Compound targets see queued writes; explicit RHS names stay committed.
struct Counter { factor: i64 }
fn App() {
    signal count = 2;
    signal doubled = count * 2;
    signal counter = Counter { factor: 3 };
    return
    <main>
        <p>{count}:{doubled}:{counter.factor}</p>
        <button onClick={
            () => {
                count *= 3;
                count *= count;
                update(counter) {
                    draft => draft.factor *= 2;
                    draft.factor *= draft.factor;
                }
            }
        }>Multiply</button>
        <button onClick={
            () => {
                count /= 3;
                count %= count;
                update(counter) {
                    draft =>
                    draft.factor /= 3;
                    draft.factor %= 5;
                }
            }
        }>Divide and take remainder</button>
    </main>
    ;
}
