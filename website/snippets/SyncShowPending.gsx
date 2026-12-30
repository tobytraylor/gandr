fn Panel() { return
    <p>Panel</p>
    ;
}

fn App() {
    signal visible = true;
    return
    <Show when={visible}>
        <Panel />
    </Show>
    ;
}
