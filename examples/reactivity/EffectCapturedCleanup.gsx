fn App() {
    signal count = 0;

    effect(count) {
        value =>
        let subscription = subscribe(value);
        cleanup(subscription) { handle =>
            unsubscribe(handle, value);
        }
        let flag = subscribeFlag(value > 0);
        cleanup(flag) { handle =>
            unsubscribeFlag(handle, value > 0);
        }
    }

    return (
        <main>
            <h1>Captured effect cleanup</h1>
            <p>{count}</p>
            <button onClick={() => count += 1}>Increment</button>
            <button onClick={() => count = count}>Keep count</button>
        </main>
    );
}
