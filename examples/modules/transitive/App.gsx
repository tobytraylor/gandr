import math from "helpers";

fn App() {
    signal value = 7;
    signal result = math::triple_plus_one(value);
    return (
        <section>
            <button onClick={() => value++}>Increment</button>
            <p>{result}</p>
        </section>
    );
}
