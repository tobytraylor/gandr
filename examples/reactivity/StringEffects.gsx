// A focused effect example: string triggers use byte-wise equality and ordinary
// effect arguments still use the untracked apply body.
fn App() {
    signal topic = "alpha";
    effect(topic) { value => record(value); }
    return <>
        <p>{topic}</p>
        <button onClick={() => topic = "beta"}>Set beta</button>
        <button onClick={() => topic = "alpha"}>Set alpha</button>
    </>;
}
