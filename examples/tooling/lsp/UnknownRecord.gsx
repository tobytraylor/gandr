import helpers from "./helpers";

fn App() {
    let missing = helpers::Missing {
        count: 1,
        label: "π 🪿"
    };
    return <p>{missing.count}</p>;
}
