import messages from "messages";

fn App() {
    signal locale = messages::Locale.en;
    effect(locale) { value => print("effect locale=", value); }
    return <main>
        <p>{locale}</p>
        <button onClick={() => locale = messages::Locale.es}>Update</button>
        <button onClick={() => locale = locale}>Keep</button>
    </main>;
}
