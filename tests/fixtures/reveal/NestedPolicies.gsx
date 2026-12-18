fn Panel(input: i64) {
    signal local = 0;
    signal result = loadPair(input + local);
    effect(result) { value => print("nested-result=", value); }
    return (
        <article>
            <p>{result}</p>
            <button onClick={() => local++}>Update panel</button>
        </article>
    );
}
fn Group(input: i64) {
    return (
        <Reveal order="__OUTER__" collapsed={__COLLAPSED__}>
            <Loading
                fallback={
                    <p>Header waiting</p>
                }
            >
                <Panel input={input * 10 + 1} />
            </Loading>
            <Reveal order="__INNER__" collapsed={__COLLAPSED__}>
                <Loading
                    fallback={
                        <p>First inner waiting</p>
                    }
                >
                    <Panel input={input * 10 + 2} />
                </Loading>
                <Loading
                    fallback={
                        <p>Second inner waiting</p>
                    }
                >
                    <Panel input={input * 10 + 3} />
                </Loading>
            </Reveal>
            <Loading
                fallback={
                    <p>Footer waiting</p>
                }
            >
                <Panel input={input * 10 + 4} />
            </Loading>
        </Reveal>
    );
}
fn App() {
    signal epoch = 1;
    signal shell = 0;
    return (
        <main>
            <Show when={epoch} keyed={true}>
                <Group input={epoch} />
            </Show>
            <button onClick={() => epoch++}>Reset</button>
            <button onClick={() => shell++}>Shell {shell}</button>
        </main>
    );
}
