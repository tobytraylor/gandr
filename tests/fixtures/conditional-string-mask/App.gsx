// Nested string conditionals keep only the active branch in the dependency
// mask while all branch values remain valid owned text fields.
fn App() {
    signal useLeft = true;
    signal useInner = true;
    signal left = "left";
    signal middle = "middle";
    signal right = "right";
    signal selected = useLeft ? (useInner ? left: middle): right;

    return (
        <section>
            <p>{selected}</p>
            <button onClick={() => left = "left!"}>Change left</button>
            <button onClick={() => middle = "middle!"}>Change middle</button>
            <button onClick={() => right = "right!"}>Change right</button>
            <button onClick={() => useInner = !useInner}>Switch inner</button>
            <button onClick={() => useLeft = !useLeft}>Switch outer</button>
        </section>
    );
}
