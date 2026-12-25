fn App() {
    ref first: HTMLElement;
    signal count = 0;
    signal focused = false;
    signal blurred = false;
    signal focusEvents = 0;
    return (
        <main>
            <input
                ref={first}
                aria-label="First"
                onFocus={
                    () => { focused = true; focusEvents += 1; count += 10; }
                }
                onBlur={() => { focused = false; blurred = true; }}
            />
            <button onClick={
                () => { first.focus(); count += 1; focused = true; }
            }>Focus and count</button>
            <button onClick={() => count += 2}>Queue count</button>
            <p>Count: {count}</p>
            <p>Focused: {focused}</p>
            <p>Blurred: {blurred}</p>
            <p>Focus events: {focusEvents}</p>
        </main>
    );
}
