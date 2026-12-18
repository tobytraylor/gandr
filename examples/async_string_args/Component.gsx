fn App() {
    signal query = "Ada";
    signal reply = confirm(query);
    return (
        <main>
            <p>Query: {query}</p>
            <p>Reply: {reply}</p>
            <button onClick={() => query = "Grace"}>Use Grace</button>
            <button onClick={() => query = "Ada"}>Use Ada</button>
        </main>
    );
}
