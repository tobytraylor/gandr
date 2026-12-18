// Every item starts immediately; an inner Reveal is one slot in the outer order.
fn Panel(id: i64, run: i64, group: i64) {
    signal result = loadItem(id, run, group);
    effect(result) { value => print("nested-item=", value); }
    return (
        <article>
            <h3>Item {id}</h3>
            <p>{itemDelay(id)} ms</p>
            <p>Ready: {result}</p>
        </article>
    );
}

fn Ordered(run: i64) {
    return (
        <Reveal order="sequential">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={1} run={run} group={1} />
            </Loading>
            <Reveal order="sequential">
                <Loading
                    fallback={
                        <article>
                            <h3>Item 2</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={2} run={run} group={1} />
                </Loading>
                <Loading
                    fallback={
                        <article>
                            <h3>Item 3</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={3} run={run} group={1} />
                </Loading>
            </Reveal>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={4} run={run} group={1} />
            </Loading>
        </Reveal>
    );
}

fn Together(run: i64) {
    return (
        <Reveal order="together">
            <Loading
                fallback={
                    <article>
                        <h3>Item 1</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={1} run={run} group={2} />
            </Loading>
            <Reveal order="sequential">
                <Loading
                    fallback={
                        <article>
                            <h3>Item 2</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={2} run={run} group={2} />
                </Loading>
                <Loading
                    fallback={
                        <article>
                            <h3>Item 3</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={3} run={run} group={2} />
                </Loading>
            </Reveal>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={4} run={run} group={2} />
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
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={1} run={run} group={3} />
            </Loading>
            <Reveal order="natural">
                <Loading
                    fallback={
                        <article>
                            <h3>Item 2</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={2} run={run} group={3} />
                </Loading>
                <Loading
                    fallback={
                        <article>
                            <h3>Item 3</h3>
                            <p role="status">Waiting…</p>
                        </article>
                    }
                >
                    <Panel id={3} run={run} group={3} />
                </Loading>
            </Reveal>
            <Loading
                fallback={
                    <article>
                        <h3>Item 4</h3>
                        <p role="status">Waiting…</p>
                    </article>
                }
            >
                <Panel id={4} run={run} group={3} />
            </Loading>
        </Reveal>
    );
}

fn App() {
    signal orderedRun = 1;
    signal togetherRun = 1;
    signal naturalRun = 1;
    return (
        <main>
            <h1>Nested Reveal groups</h1>
            <p>Items 2 and 3 form one composite slot. Every request starts immediately.</p>
            <section>
                <header>
                    <h2>Sequential → sequential</h2>
                    <button
                        onClick={() => orderedRun++}
                    >Reset sequential</button>
                </header>
                <p>Item 1 appears first. Item 3 waits behind the slower item 2, then items 2, 3 and 4 appear together.</p>
                <div role="group">
                    <Show when={orderedRun} keyed={true}>
                        <Ordered run={orderedRun} />
                    </Show>
                </div>
            </section>
            <section>
                <header>
                    <h2>Together → sequential</h2>
                    <button
                        onClick={() => togetherRun++}
                    >Reset together</button>
                </header>
                <p>All four items appear together when the slowest item is ready. The boxes stay in 1, 2, 3, 4 order.</p>
                <div role="group">
                    <Show when={togetherRun} keyed={true}>
                        <Together run={togetherRun} />
                    </Show>
                </div>
            </section>
            <section>
                <header>
                    <h2>Natural → natural</h2>
                    <button onClick={() => naturalRun++}>Reset natural</button>
                </header>
                <p>Each item appears as soon as it arrives: 3, then 4, then 1, then 2. The boxes keep their 1, 2, 3, 4 positions.</p>
                <div role="group">
                    <Show when={naturalRun} keyed={true}>
                        <Natural run={naturalRun} />
                    </Show>
                </div>
            </section>
        </main>
    );
}
