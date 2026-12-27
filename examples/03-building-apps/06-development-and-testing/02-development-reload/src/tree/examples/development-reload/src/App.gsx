import scales from "../helpers";

fn App() {
    signal count = 0;
    signal doubled = scales::identity(count * 2);

    return (
        <section>
            <button onClick={() => count++}>Increment</button>
            <p>Count: {count}</p>
            <p>Doubled: {doubled}</p>
        </section>
    );
}
