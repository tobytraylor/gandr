// Scalar scheduling conformance: committed reads, queued updates and explicit flush.
fn App() {
    signal count = 0;
    signal doubled = count * 2;
    signal seen = -1;
    signal previewed = -1;
    signal memoSeen = -1;
    signal memoPreviewed = -1;
    signal offset = 1;
    let[legacy, put] = createSignal(0);

    effect(doubled) { value => print("effect=", value); }

    return (
        <section>
            <p>{count} {doubled} {seen} {previewed} {memoSeen} {memoPreviewed} {
                offset
            } {legacy}
            </p>
            <button
                onClick={
                    () => {
                        count = 5;
                        seen = count;
                        previewed = latest(count);
                        memoSeen = doubled;
                        memoPreviewed = latest(doubled);
                    }
                }
            >Read committed and latest</button>
            <button
                onClick={() => { count++; count++; }}
            >Increment twice</button>
            <button
                onClick={() => { count = count + 1; count = count + 1; }}
            >Assign twice</button>
            <button
                onClick={
                    () => {
                        count = 7;
                        flush();
                        seen = count;
                        memoSeen = doubled;
                        count++;
                    }
                }
            >Explicit flush</button>
            <button
                onClick={() => { count = 11; count = 0; }}
            >Restore zero</button>
            <button
                onClick={() => { count += 2; count -= 1; count--; count++; }}
            >Compound updates</button>
            <button
                onClick={
                    () => {
                        count = 3;
                        previewed = latest(count * 2);
                        seen = count;
                    }
                }
            >Preview expression</button>
            <button
                onClick={() => { offset = 10; count += offset; }}
            >Committed operand</button>
            <button
                onClick={
                    () => {
                        put(value => value + 1);
                        put(value => value + 1);
                        seen = legacy;
                        previewed = latest(legacy);
                    }
                }
            >Legacy updaters</button>
            <button
                onClick={
                    () => {
                        count = 9;
                        seen = untrack(count);
                        previewed = latest(untrack(count));
                    }
                }
            >Untracked reads</button>
        </section>
    );
}
