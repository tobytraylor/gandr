// A synchronous conditional memo tracks the selected branch at runtime.
// Changing the inactive branch does not recompute the selected value.
fn App() {
    signal useLeft = true;
    signal left = 10;
    signal right = 20;
    signal selected = useLeft ? left: right;

    return (
        <section>
            <p>Selected: <strong>{selected}</strong></p>
            <button onClick={() => left++}>Change left</button>
            <button onClick={() => right++}>Change right</button>
            <button onClick={() => useLeft = !useLeft}>Switch branch</button>
        </section>
    );
}
