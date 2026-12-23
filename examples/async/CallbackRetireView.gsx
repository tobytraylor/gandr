fn Child<onRetire: fn()>() {
    signal local = 0;
    return <button onClick={() => { onRetire(); local = 99; }}>Retire</button>;
}

fn App() {
    signal visible = true;
    signal result = loadValue(1);

    fn retire() {
        visible = false;
        flush();
    }

    return (
        <section>
            <p>Visible: {visible}</p>
            <p>Result: {result}</p>
            <Show when={visible}><Child onRetire={retire} /></Show>
        </section>
    );
}
