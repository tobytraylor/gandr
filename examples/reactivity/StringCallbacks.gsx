fn MessageButton<onMessage: fn(string)>(label: string, text: string) {
    return (
        <button onClick={() => onMessage(text)}>{label}</button>
    );
}

fn StringCallbacks() {
    signal first = "one";
    signal second = "two";
    signal source = "live";
    fn setFirst(value: string) { first = value; }
    fn setSecond(value: string) { second = value; }
    return (
        <main>
            <MessageButton
                label="Literal message"
                text="hello"
                onMessage={setFirst}
            />
            <MessageButton
                label="Live message"
                text={source}
                onMessage={setSecond}
            />
            <button onClick={() => source = "updated"}>Update source</button>
            <p>{first}</p>
            <p>{second}</p>
        </main>
    );
}

fn App() { return (
        <StringCallbacks />
    );
}
