// Async-view callback proof: the callback mutates only a local source.  The
// async result is already ready and independent, so flush must publish inline.
fn Child<onChange: fn()>() {
    return
    <button onClick={() => onChange()}>Run callback</button>
    ;
}

fn App() {
    signal input = 1;
    signal held = loadValue(input);
    signal local = 0;
    signal result = loadValue(1);
    signal seen = 0;

    effect(local) { value => print("callback-local=", value); }

    fn onChange() {
        local += 1;
        flush();
        local += 1;
        flush();
        seen = local;
    }

    fn changeInput() {
        input += 1;
        flush();
    }

    return (
        <section>
            <p>Local: {local}</p>
            <p>Input: {input}</p>
            <p>Held: {held}</p>
            <p>Result: {result}</p>
            <p>Seen: {seen}</p>
            <Child onChange={onChange} />
            <Child onChange={changeInput} />
        </section>
    );
}
