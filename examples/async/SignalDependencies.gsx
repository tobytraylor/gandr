fn App() {
    signal input = 2;
    signal first = loadPair(input);
    signal key = first + 1;
    signal second = loadPair(key);
    signal total = first + second;
    signal activity = 0;
    return (
        <section>
            <button onClick={() => input++}>{total}</button>
            <button onClick={() => { activity++; refresh(second); }}>{activity}</button>
        </section>
    );
}
