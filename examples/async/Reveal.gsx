// Each section starts the same four requests; Reveal only controls visibility.
fn Item(id: i64, run: i64, group: i64) {
    signal result = loadItem(id, run, group);
    return (
        <article>
            <h3>Item {id}</h3>
            <p>{itemDelay(id)} ms</p>
            <p>Ready: {result}</p>
        </article>
    );
}

fn Together(run: i64) {
    return (
        <Reveal order="together">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={1} run={run} group={1} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 2</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={2} run={run} group={1} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 3</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={3} run={run} group={1} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={4} run={run} group={1} />
            </Loading>
        </Reveal>
    );
}

fn Sequential(run: i64) {
    return (
        <Reveal order="sequential">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={1} run={run} group={2} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 2</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={2} run={run} group={2} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 3</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={3} run={run} group={2} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={4} run={run} group={2} />
            </Loading>
        </Reveal>
    );
}

fn Natural(run: i64) {
    return (
        <Reveal order="natural">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={1} run={run} group={3} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 2</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={2} run={run} group={3} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 3</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={3} run={run} group={3} />
            </Loading>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p>Request in flight</p>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Item id={4} run={run} group={3} />
            </Loading>
        </Reveal>
    );
}

fn App() {
    signal togetherRun = 1;
    signal sequentialRun = 1;
    signal naturalRun = 1;
    return (
        <main>
            <h1>Same work. Different reveal order.</h1>
            <p>All four requests start together. Item 3 finishes first, then 4, 1 and 2.</p>
            <button
                onClick={
                    () => { togetherRun++; sequentialRun++; naturalRun++; }
                }
            >Reset all groups</button>
            <section>
                <header>
                    <h2>Together</h2>
                    <button
                        onClick={() => togetherRun++}
                    >Reset together</button>
                </header>
                <p>Wait until all four items are ready.</p>
                <div role="group">
                    <Show when={togetherRun} keyed={true}>
                        <Together run={togetherRun} />
                    </Show>
                </div>
            </section>
            <section>
                <header>
                    <h2>Sequential</h2>
                    <button
                        onClick={() => sequentialRun++}
                    >Reset sequential</button>
                </header>
                <p>Reveal in input order. Item 3 waits behind items 1 and 2.</p>
                <div role="group">
                    <Show when={sequentialRun} keyed={true}>
                        <Sequential run={sequentialRun} />
                    </Show>
                </div>
            </section>
            <section>
                <header>
                    <h2>Natural</h2>
                    <button onClick={() => naturalRun++}>Reset natural</button>
                </header>
                <p>Reveal each item as soon as it is ready.</p>
                <div role="group">
                    <Show when={naturalRun} keyed={true}>
                        <Natural run={naturalRun} />
                    </Show>
                </div>
            </section>
        </main>
    );
}
