import metrics from "helpers";

fn StatsView(stats: metrics::Summary) {
    return
    <p>{stats.total} ({stats.positive})</p>
    ;
}

fn App() {
    signal count = 2;
    signal stats = metrics::summarize(count);
    return (
        <main>
            <button onClick={() => count = count + 1}>Increment</button>
            <button onClick={() => count = 0}>Zero</button>
            <StatsView stats={stats} />
        </main>
    );
}
