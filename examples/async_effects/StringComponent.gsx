fn App() {
    signal input = 1;
    signal message = loadLabel(input);
    signal active = true;

    effect(message) { text => observe_text(text, "fixed π", input); }
    effect(active) { flag => observe_flag(flag, input); }

    return (
        <main>
            <p>Input: <span>{input}</span></p>
            <p>Message: <span>{message}</span></p>
            <p>Active: <span>{active}</span></p>
            <button onClick={() => input++}>Change input</button>
            <button onClick={() => refresh(message)}>Refresh message</button>
            <button onClick={() => active = !active}>Toggle active</button>
        </main>
    );
}
