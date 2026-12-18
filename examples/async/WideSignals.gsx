// Capacity proof: eight independent async signals under one static owner.
fn App() {
    signal input = 17;
    signal value0 = loadPair(input);
    signal value1 = loadPair(input + 1);
    signal value2 = loadPair(input + 2);
    signal value3 = loadPair(input + 3);
    signal value4 = loadPair(input + 4);
    signal value5 = loadPair(input + 5);
    signal value6 = loadPair(input + 6);
    signal value7 = loadPair(input + 7);
    return (
        <main>
            <button onClick={() => input++}>Next</button>
            <p>{value0}</p>
            <p>{value1}</p>
            <p>{value2}</p>
            <p>{value3}</p>
            <p>{value4}</p>
            <p>{value5}</p>
            <p>{value6}</p>
            <p>{value7}</p>
        </main>
    );
}
