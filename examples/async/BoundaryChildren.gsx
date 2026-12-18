// Boundaries compose directly. No helper component is needed just to nest them.
fn Panel(input: i64) {
    signal result = loadPair(input);
    return (
        <article>
            <h3>Panel {input}</h3>
            <p>Result: {result}</p>
        </article>
    );
}
fn App() {
    signal input = 3;
    return (
        <main>
            <h1>Direct boundary children</h1>
            <p>The outer boundaries have no data of their own. Their shell appears immediately while the leaf panels load.</p>
            <Loading
                fallback={
                    <p role="status">Outer shell pending…</p>
                }
            >
                <Reveal order="natural">
                    <Loading
                        fallback={
                            <p role="status">Wrapper pending…</p>
                        }
                    >
                        <Loading
                            fallback={
                                <p role="status">First panel pending…</p>
                            }
                        >
                            <Panel input={input} />
                        </Loading>
                    </Loading>
                    <Loading
                        fallback={
                            <p role="status">Second panel pending…</p>
                        }
                    >
                        <Panel input={input + 10} />
                    </Loading>
                </Reveal>
            </Loading>
            <button onClick={() => input++}>Update both panels</button>
        </main>
    );
}
