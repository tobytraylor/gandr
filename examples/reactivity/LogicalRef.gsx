fn App() {
    ref field: HTMLElement;
    return (
        <main>
            <input ref={field} aria-label="Target" />
            <button onClick={() => field.focus()}>Focus input</button>
        </main>
    );
}
