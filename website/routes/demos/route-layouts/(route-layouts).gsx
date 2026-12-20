fn Page() {
    signal count = 10;
    return <>
        <Title>Layout index / Gandr</Title>
        <h2>Index page</h2>
        <p>Page count: {count}</p>
        <button onClick={() => count++}>Increment page</button>
        <a
            href="/source/page/demos/route-layouts"
        >View route sources</a>
    </>;
}
