fn App() {
    ref field: HTMLElement;
    signal focused = false;
    return (
        <main>
            <input
                ref={field}
                aria-label="Target"
                onFocus={() => focused = true}
                onBlur={() => focused = false}
            />
            <button onClick={() => field.focus()}>Focus input</button>
            <button onClick={() => field.blur()}>Blur input</button>
            <p>Focused: {focused}</p>
        </main>
    );
}
