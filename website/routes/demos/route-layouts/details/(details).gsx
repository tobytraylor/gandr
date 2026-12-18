fn Page() {
    signal count = 20;
    return <>
        <Title>Nested page / Gandr</Title>
        <h3>Nested page</h3>
        <p>Page count: {count}</p>
        <button onClick={() => count++}>Increment page</button>
        <a
            href="/source/page/demos/route-layouts/details"
        >View route sources</a>
    </>;
}
