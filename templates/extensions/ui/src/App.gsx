import.ui;

fn App() {
    signal activations = 0;
    fn activated(value: i64) { activations += value; }
    return (
        <main>
            <h1>Gandr UI starter</h1>
            <Button disabled={false} onActivate={activated}>Save</Button>
            <p>Activations: {activations}</p>
        </main>
    );
}
