fn Input(field: HTMLElement) {
    signal focused = false;
    signal blurRequested = false;
    return (
        <section>
            <input
                ref={field}
                aria-label="Target"
                onFocus={() => focused = true}
                onBlur={() => focused = false}
            />
            <button onClick={() => { field.blur(); blurRequested = true; }}>Blur input</button>
            <p>Focused: {focused}</p>
            <p>Blur requested: {blurRequested}</p>
        </section>
    );
}

fn ForwardedInput(field: HTMLElement) {
    return
    <Input field={field} />
    ;
}

fn App() {
    ref field: HTMLElement;
    return (
        <main>
            <button onClick={() => field.focus()}>Focus input</button>
            <ForwardedInput field={field} />
        </main>
    );
}
