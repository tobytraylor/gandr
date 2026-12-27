fn App() {
    signal input = 2;
    signal value: NestedOuter = loadNested(input);
    return
    <section>
        <p>{value.inner.label}</p>
        <p>{value.inner.count}</p>
        <p>{value.active}</p>
        <button onClick={() => input++}>Next</button>
    </section>
    ;
}
