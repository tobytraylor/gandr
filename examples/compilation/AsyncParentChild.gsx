fn Metric(input: i64) {
    signal metric = loadPair(input);
    return (
        <section>
            <h2>Nested metric</h2>
            <p>Metric: {metric}</p>
        </section>
    );
}

fn Profile(input: i64) {
    signal profile = loadPair(input);
    return (
        <section>
            <h2>Nested profile</h2>
            <p>Profile: {profile}</p>
        </section>
    );
}

fn App() {
    signal input = 3;
    signal summary = loadPair(input);
    return (
        <main>
            <h1>Async parent and child</h1>
            <p>Summary: {summary}</p>
            <Metric input={input + 10} />
            <Metric input={input + 20} />
            <Profile input={input + 30} />
            <button onClick={() => input++}>Next input</button>
        </main>
    );
}
