fn BranchDependencies() {
    signal useLeft = true;
    signal left = 1;
    signal right = 20;
    signal result = useLeft ? loadLeft(left): loadRight(right);

    return (
        <section>
            <h1>Selected async dependencies</h1>
            <p>Left selected: <strong>{useLeft}</strong></p>
            <p>Left input: <strong>{left}</strong></p>
            <p>Right input: <strong>{right}</strong></p>
            <p>Result: <strong>{result}</strong></p>
            <button onClick={() => useLeft = !useLeft}>Switch branch</button>
            <button onClick={() => left++}>Change left</button>
            <button onClick={() => right++}>Change right</button>
            <button onClick={() => refresh(result)}>Refresh selected</button>
        </section>
    );
}
