// Shared/browser code. The public declaration is in Server.gsx.
fn App() {
    signal id = 17;
    signal result = loadProfile(id);
    return (
        <main>
            <p>Profile: {result}</p>
            <button onClick={() => id++}>Reload</button>
        </main>
    );
}
