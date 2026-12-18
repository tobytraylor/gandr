// Functions.gsx is shared; Server.gsx supplies the extracted server functions.
fn App() {
    signal input = 17;
    signal multiplier = 3;
    signal first = getScore(product(input, 1), multiplier);
    signal second = loadScore(input + 10, multiplier);
    signal total = first + second;
    signal local = product(input, multiplier);
    signal includeAll = false;
    signal matched: bool = matches(input, 17, includeAll);
    signal allMatched = both(matched, includeAll);
    signal application: string = loadApplicationName();

    return (
        <section>
            <h1>Typed server functions</h1>
            <p>Application: <span>{application}</span></p>
            <p>Input: <strong>{input}</strong></p>
            <p>Multiplier: <strong>{multiplier}</strong></p>
            <p>First score: <span>{first}</span></p>
            <p>Second score: <span>{second}</span></p>
            <p>Total: <span>{total}</span></p>
            <p>Local product: <span>{local}</span></p>
            <p>Inline product: <span>{product(input, multiplier)}</span></p>
            <p>Include all: <span>{includeAll}</span></p>
            <p>Matched: <span>{matched}</span></p>
            <p>All matched: <span>{allMatched}</span></p>
            <button onClick={() => input++}>Next input</button>
            <button onClick={() => { input++; input++; }}>Next twice</button>
            <button onClick={() => input = -10}>Fail lookup</button>
            <button onClick={() => input = 40}>Load input 40</button>
            <button onClick={() => multiplier++}>Increase multiplier</button>
            <button
                onClick={() => includeAll = !includeAll}
            >Toggle include all</button>
        </section>
    );
}
