import empty from "./empty";

fn App() {
    let profile = empty::make(42);
    return <p>{profile.count}</p>;
}
