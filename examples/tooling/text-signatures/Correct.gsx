import helpers from "./helpers";

fn App() {
    let label = helpers::copy("π <🪿>");
    let length = helpers::length("π 🪿");
    return
    <p>{label}:{length}</p>
    ;
}
