// Named Children parameters use ordinary typed props; nested markup remains the
// canonical body slot named children. The footer has an intentional empty default.
fn Panel(heading: Children, children: Children, footer: Children =
    <></>) {
    return (
        <section>
            <Frame heading={heading} />
            <main>{children}</main>
            <footer>{footer}</footer>
        </section>
    );
}

fn Frame(heading: Children) {
    return
    <header>{heading}</header>
    ;
}

fn Badge() {
    signal count = 0;
    return
    <button onClick={() => count++}>Badge {count}</button>
    ;
}

fn App() {
    signal clicks = 0;
    return (
        <Panel heading={
            <>
                <h1>Named heading</h1>
                <Badge />
            </>}>
            <button onClick={() => clicks++}>Nested body {clicks}</button>
        </Panel>
    );
}
