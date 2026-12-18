fn Item(value: i64) {
    signal result = loadPair(value);
    return
    <section>
        <p>{result}</p>
    </section>
    ;
}

fn App() {
    signal first = 3;
    signal second = 4;
    return (
        <main>
            <h1>Reveal boundary</h1>
            <Reveal order="sequential">
                <Loading
                    fallback={
                        <p>Waiting one</p>
                    }
                >
                    <Item value={first} />
                </Loading>
                <Loading
                    fallback={
                        <p>Waiting two</p>
                    }
                >
                    <Item value={second} />
                </Loading>
            </Reveal>
        </main>
    );
}
