fn App() {
    signal count = 0;

    effect(count) {
        value =>
        let subscription = subscribe(value);
        cleanup(subscription) { handle =>
            unsubscribe(handle);
        }
        let secondary = subscribe(value + 1);
        cleanup(secondary) { handle =>
            unsubscribe(handle);
        }
    }

    return (
        <main>
            <h1>Effect cleanup</h1>
            <p>{count}</p>
            <button onClick={() => count += 1}>Increment</button>
            <button onClick={() => count = count}>Keep count</button>
        </main>
    );
}
