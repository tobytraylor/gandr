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

fn Counter(seed: i64) {
    signal local = untrack(seed);
    return <>
        <p>Child: {local}</p>
        <button onClick={() => local++}>Increment child</button>
    </>;
}

fn App() {
    signal count = 0;
    return (
        <Forward>
            <Frame>
                <p>Parent: {count}</p>
                <button onClick={() => count++}>Increment parent</button>
                <Counter seed={10} />
            </Frame>
        </Forward>
    );
}
