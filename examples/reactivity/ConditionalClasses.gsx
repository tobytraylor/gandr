// Solid-style conditional classes. Object keys are class tokens and values
// are Goose booleans; the compiler emits one retained class binding per key.
fn App() {
    signal active = false;
    signal disabled = true;
    return (
        <section>
            <button
                class={
                    [
                        "base",
                        { "active highlighted": active, disabled: disabled }
                    ]
                }
                onClick={() => { active = !active; disabled = !disabled; }}
            >
                Toggle classes
            </button>
        </section>
    );
}
