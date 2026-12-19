fn App() {
    signal query = "";
    signal submitted = "";
    signal response = submittedLength(submitted);

    return
    <section>
        <form onSubmit={() => submitted = query}>
            <input
                value={query}
                onInput={(event) => query = event.currentTarget.value}
                required
            />
            <button type="submit">Search</button>
        </form>
        <p>Submitted: {submitted}</p>
        <p>Response: {response}</p>
    </section>
    ;
}
