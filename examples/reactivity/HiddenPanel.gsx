fn HiddenPanel() {
    signal hidden = false;
    signal count = 0;
    return (
        <section>
            <button onClick={() => hidden = !hidden}>Toggle panel</button>
            <div hidden={hidden}>
                <p>Retained count: {count}</p>
            </div>
            <button onClick={() => count++}>Increment retained count</button>
        </section>
    );
}
