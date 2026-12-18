fn CustomAttributes() {
    signal active = true;
    signal count = 0;
    return (
        <section
            aria-labelledby="custom-attributes-heading"
            data-testid="custom-attributes"
        >
            <h2 id="custom-attributes-heading">Accessible custom attributes</h2>
            <button
                aria-expanded={active}
                aria-pressed={active}
                data-state={active ? "active": "idle"}
                data-count={count}
                onClick={() => { active = !active; count++; }}
            >
                Toggle state
            </button>
        </section>
    );
}
