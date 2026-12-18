fn Panel() {
    return
    <aside>left<strong>panel</strong>right</aside>
    ;
}

fn App() {
    signal count = 1;
    signal shown = true;
    return
    <main>
        <p title="a&b">Hello <strong>world</strong> café</p>
        <p>{count}</p>
        <input disabled={count > 1} />
        <div class={["card", { active: count > 1 }]}>
            <span>tail</span>
        </div>
        <p>{shown}</p>
        <Panel />
        <button onClick={() => count++}>Next</button>
        <button onClick={() => shown = !shown}>Toggle</button>
    </main>
    ;
}
