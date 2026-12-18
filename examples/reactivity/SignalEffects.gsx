// Executable language conformance example; no manually authored graph or event IDs.
fn Meter(start: i64) {
    let factor = 2;
    signal count = untrack(start);
    signal offset = 10;
    signal doubled = count * factor;
    signal biased = count + untrack(offset);
    signal frozen = untrack(count);
    signal positive = count > 0;

    effect(doubled) { value =>
        print("doubled=", value, ";offset=", offset);
    }
    effect(positive) { value =>
        print("positive=", value);
    }
    effect(untrack(count)) { value =>
        print("initial=", value);
    }

    return (
        <section>
            <p>{count} · {doubled} · {biased} · {frozen}</p>
            <button onClick={() => count++}>Increment</button>
            <button onClick={() => offset++}>Change offset</button>
            <button onClick={() => count = count}>No change</button>
            <button
                onClick={() => { count++; count++; }}
            >Increment twice</button>
        </section>
    );
}
fn App() { return (
        <main>
            <Meter start={0} />
            <Meter start={5} />
        </main>
    );
}
