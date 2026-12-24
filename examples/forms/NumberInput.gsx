fn App() {
    signal amount = "2.50";
    signal saved = "";
    signal submissions = 0;
    signal lastKey = "";
    return (
        <main>
            <h1>Number input</h1>
            <form onSubmit={() => { saved = amount; submissions++; }}>
                <label>Amount
                    <input
                        type="number"
                        name="amount"
                        min="0"
                        max="100"
                        step="0.01"
                        required={true}
                        value={amount}
                        onInput={(event) => amount = event.currentTarget.value}
                        onKeyDown={(event) => lastKey = event.key}
                    />
                </label>
                <button type="submit">Save amount</button>
            </form>
            <button type="button" onClick={() => amount = "7.25"}>Use 7.25</button>
            <p>Current: {amount}</p>
            <p>Saved: {saved}</p>
            <p>Submissions: {submissions}</p>
            <p>Last key: {lastKey}</p>
        </main>
    );
}
