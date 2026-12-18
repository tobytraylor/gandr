fn Frame(children: Children) {
    return (
        <section>{children}</section>
    );
}

fn Forward(children: Children) {
    return (
        <Frame>{children}</Frame>
    );
}

fn Panel(input: i64) {
    signal local = 1;
    signal result = loadPair(input + local);
    return <>
        <p>{result}</p>
        <button onClick={() => local++}>Update panel</button>
    </>;
}

fn App() {
    signal shared = 2;
    return (
        <main>
            <Forward>
                <Panel input={shared} />
                <Panel input={shared} />
            </Forward>
            <Panel input={shared} />
            <button onClick={() => shared++}>Update all</button>
        </main>
    );
}
