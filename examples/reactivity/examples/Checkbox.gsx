fn App() {
    signal agreed = false;
    signal count = 0;
    return (
        <main>
            <button onClick={() => agreed = true}>Accept</button>
            <button onClick={() => agreed = false}>Reject</button>
            <label>
                <input
                    type="checkbox"
                    checked={agreed}
                    onChange={(event) => agreed = event.currentTarget.checked}
                />
                Accept terms
            </label>
            <p>{agreed}</p>
            <p>Unrelated count: {count}</p>
            <button onClick={() => count++}>Unrelated update</button>
        </main>
    );
}
