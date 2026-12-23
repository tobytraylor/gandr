import bad_text from "./bad-text";

fn App() {
    let profile = bad_text::make(42);
    return <p>{profile.label}</p>;
}
