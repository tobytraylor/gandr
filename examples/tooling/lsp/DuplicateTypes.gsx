import duplicate from "./duplicate";

fn App() {
    let mode = duplicate::Mode.cold;
    return <p>{mode}</p>;
}
