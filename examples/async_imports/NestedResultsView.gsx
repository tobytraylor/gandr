import nested_result_helpers from "./nested_result_helpers";

fn App() {
    signal id = 7;
    signal profile = loadNested(id);
    return
    <main>
        <p>{profile.inner.count}</p>
        <p>{profile.inner.label}</p>
        <button onClick={() => id++}>Refresh</button>
    </main>
    ;
}
