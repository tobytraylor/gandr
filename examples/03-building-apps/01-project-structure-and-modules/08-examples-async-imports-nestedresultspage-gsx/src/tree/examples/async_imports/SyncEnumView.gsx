import sync_enum_modes from "./sync_enum_modes";

fn App() {
    signal id = 1;
    signal result = App(id);
    signal mode = selected(id > 0);
    signal caption = label(mode);
    signal warm = isWarm(mode);

    return
    <section>
        <p>Mode: {mode}</p>
        <p>Label: {caption}</p>
        <p>Warm: {warm}</p>
        <p>Result: {result}</p>
        <button onClick={() => id = -id}>Toggle</button>
    </section>
    ;
}
