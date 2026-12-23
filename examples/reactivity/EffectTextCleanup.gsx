fn App() {
    signal label = "one";
    signal generation = 0;
    effect(label) {
        value =>
        print("label trigger ", value);
    }
    effect(generation) {
        value =>
        let subscription: i64 = subscribeLabel(label);
        cleanup(subscription) { handle =>
            unsubscribeLabel(handle, label);
        }
        let mirror: i64 = subscribeLabel(label);
        cleanup(mirror) { handle =>
            unsubscribeLabel(handle, label);
        }
    }
    return (
        <main>
            <h1>Owned text cleanup</h1>
            <p>{label}</p>
            <button onClick={() => label = "two π 🪿"}>Rename</button>
            <button onClick={() => generation += 1}>Trigger cleanup</button>
            <button onClick={() => label = label}>Keep label</button>
        </main>
    );
}
