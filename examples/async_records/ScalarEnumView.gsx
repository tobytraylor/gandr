fn App() {
    signal id=0;
    signal mode=loadMode(id);
    signal ready=readyMode(id);
    return (
        <section>
            <p>Mode: <span>{mode}</span></p>
            <p>Ready: <span>{ready}</span></p>
            <button onClick={() => id++}>Next</button>
        </section>
    );
}
