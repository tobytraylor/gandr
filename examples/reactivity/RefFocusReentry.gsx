fn App() {
    ref first: HTMLElement;
    ref second: HTMLElement;
    signal firstFocused = false;
    signal secondFocused = false;
    signal firstBlurred = false;
    signal secondBlurred = false;
    return (
        <main>
            <input
                ref={first}
                aria-label="First"
                onFocus={() => firstFocused = true}
                onBlur={() => { firstFocused = false; firstBlurred = true; }}
            />
            <button onClick={() => first.focus()}>Focus first</button>
            <input
                ref={second}
                aria-label="Second"
                onFocus={() => secondFocused = true}
                onBlur={() => { secondFocused = false; secondBlurred = true; }}
            />
            <button onClick={() => second.focus()}>Focus second</button>
            <p>First: {firstFocused}:{firstBlurred}</p>
            <p>Second: {secondFocused}:{secondBlurred}</p>
        </main>
    );
}
