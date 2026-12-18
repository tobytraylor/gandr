fn Danger(input: i64) {
    signal user = loadUser(input);
    signal text = loadText(input);
    signal quotient = 100 /(input - 1);
    return (
        <p>{user.name}: {text}; {quotient}</p>
    );
}
fn Wrapper(input: i64) {
    return (
        <section>
            <Danger input={input} />
        </section>
    );
}
fn Sibling(input: i64) {
    signal text = loadText(input);
    return (
        <p>{text}</p>
    );
}
fn App() {
    signal shared = 2;
    return (
        <main>
            <Wrapper input={shared} />
            <Sibling input={shared} />
            <button onClick={() => shared = 1}>Change parent</button>
        </main>
    );
}
