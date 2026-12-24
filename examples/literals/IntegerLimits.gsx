// B005: signed i64 literal boundaries in ordinary GSX markup.
fn App() {
    return (
        <main>
            <p id="max">9223372036854775807</p>
            <p id="min">{-9223372036854775808}</p>
            <p id="zero">{-0}</p>
            <p id="sum">{9223372036854775806 + 1}</p>
        </main>
    );
}
