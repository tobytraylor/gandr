import people from "helpers";

fn App() {
    signal person = people::profile();
    signal size = people::summarize(person);
    return (
        <main>
            <p>{size}</p>
            <button onClick={
                () => update(person) { draft => draft.title = "日本"; }
            }>Exact UTF-8</button>
            <button onClick={
                () => update(person) { draft => draft.title = ""; }
            }>Empty UTF-8</button>
        </main>
    );
}
