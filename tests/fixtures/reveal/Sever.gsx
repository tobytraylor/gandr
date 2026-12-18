fn Panel(input: i64) {
    signal result = loadPair(input);
    return (
        <p>Result {result}</p>
    );
}
fn Wrapper(input: i64) {
    signal result = loadPair(input);
    return (
        <section>
            <p>Outer {result}</p>
            <Reveal order="sequential">
                <Loading
                    fallback={
                        <p>Pending 10</p>
                    }
                >
                    <Panel input={input + 10} />
                </Loading>
                <Loading
                    fallback={
                        <p>Pending 20</p>
                    }
                >
                    <Panel input={input + 20} />
                </Loading>
            </Reveal>
        </section>
    );
}
fn Group(input: i64) {
    return (
        <main>
            <Reveal order="together">
                <Loading
                    fallback={
                        <p>Outer pending</p>
                    }
                >
                    <Wrapper input={input} />
                </Loading>
                <Loading
                    fallback={
                        <p>Pending 30</p>
                    }
                >
                    <Panel input={input + 30} />
                </Loading>
            </Reveal>
            <Reveal order="natural">
                <Loading
                    fallback={
                        <p>Pending 40</p>
                    }
                >
                    <Panel input={input + 40} />
                </Loading>
            </Reveal>
        </main>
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
