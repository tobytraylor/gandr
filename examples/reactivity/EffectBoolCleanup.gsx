fn App() {
    signal enabled = false;
    effect(enabled) {
        value =>
        let subscription: bool = subscribeFlag(value);
        cleanup(subscription) { handle =>
            unsubscribeFlag(handle);
        }
    }
    return (<main><p>{enabled}</p><button onClick={() => enabled = !enabled}>Toggle</button></main>);
}
