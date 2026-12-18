fn Details(input: i64) {
    signal first = loadPair(input);
    signal second = loadPair(input + 10);
    return (
        <>
            Both values:
            <p>{first}</p><p>{second}</p></>
    );
}

fn App() {
    signal input = 3;
    return (
        <Loading
            fallback={
                <p>Waiting for both</p>
            }
        >
            <Details input={input} />
        </Loading>
    );
}
