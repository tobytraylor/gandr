fn Dashboard() {
    signal month = 1;
    signal revenue = readMetric(100 + month);
    signal expenses = readMetric(200 + month);
    signal profit = revenue - expenses;
    return (
        <section>
            <h3>{month == 1 ? "January": "February"}</h3>
            <p>Revenue {revenue} · Expenses {expenses} · Profit {profit}</p>
            <button onClick={() => month = 2}>Show February</button>
        </section>
    );
}

fn Activity() {
    signal revision = 0;
    signal updates = readMetric(300 + revision);
    return (
        <aside>
            <p>Activity {updates}</p>
            <button onClick={() => revision++}>Refresh activity</button>
        </aside>
    );
}

fn App() {
    return (
        <main>
            <Dashboard />
            <Activity />
        </main>
    );
}
