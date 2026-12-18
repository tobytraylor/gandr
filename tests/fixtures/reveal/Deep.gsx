fn Panel(input: i64) {
    signal result = loadPair(input);
    return (
        <p>Result {result}</p>
    );
}
fn Group(input: i64) {
    return (
        <Reveal order="sequential" collapsed={true}>
            <Loading
                fallback={
                    <p>Pending 0</p>
                }
            >
                <Panel input={input + 0} />
            </Loading>
            <Reveal order="together">
                <Loading
                    fallback={
                        <p>Pending 1</p>
                    }
                >
                    <Panel input={input + 1} />
                </Loading>
                <Reveal order="natural">
                    <Loading
                        fallback={
                            <p>Pending 2</p>
                        }
                    >
                        <Panel input={input + 2} />
                    </Loading>
                    <Loading
                        fallback={
                            <p>Pending 3</p>
                        }
                    >
                        <Panel input={input + 3} />
                    </Loading>
                </Reveal>
            </Reveal>
            <Loading
                fallback={
                    <p>Pending 4</p>
                }
            >
                <Panel input={input + 4} />
            </Loading>
        </Reveal>
    );
}
fn App() {
    signal epoch = 1;
    return (
        <main>
            <Show when={epoch} keyed={true}>
                <Group input={epoch} />
            </Show>
            <button onClick={() => epoch++}>Reset</button>
        </main>
    );
}
