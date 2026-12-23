import profiles from "./profiles";

fn App() {
    let profile = profiles::make(42);
    return <p>{profile.label}:{profile.count}</p>;
}
