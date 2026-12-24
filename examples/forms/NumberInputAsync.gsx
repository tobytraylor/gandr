fn App() {
    signal amount = "2.50";
    signal saved = "";
    signal response = submitAmount(saved);
    return (
        <main>
            <h1>Async number input</h1>
            <form onSubmit={() => saved = amount}>
                <label>Amount
                    <input
                        type="number"
                        min="0"
                        max="100"
                        step="0.01"
                        required={true}
                        value={amount}
                        onInput={(event) => amount = event.currentTarget.value}
                    />
                </label>
                <button type="submit">Submit amount</button>
            </form>
            <p>Current: {amount}</p>
            <p>Submitted: {saved}</p>
            <p>Response: {response}</p>
        </main>
    );
}
