import summaries from "helpers";

fn SummaryView(value: summaries::Summary) {
    return (
        <p>{value.total} ({value.positive})</p>
    );
}

fn App() {
    signal count = 2;
    signal seed = summaries::make(count);
    signal summary = summaries::summarize(seed);
    signal total = summaries::total(summary);
    signal label = summaries::decorate(
        summary,
        false,
        summaries::Locale.fr,
        "ok"
    );
    return <>
        <button onClick={() => count = count + 1}>Increment</button>
        <button onClick={() => count = 0}>Zero</button>
        <SummaryView value={summary} />
        <p>{total} {label}</p>
    </>;
}
