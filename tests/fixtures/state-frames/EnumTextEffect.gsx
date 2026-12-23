import messages from "messages";

fn App() {
    signal locale = messages::Locale.en;
    signal label = "Ada π 🪿";
    effect(locale) { value => print("effect locale=", value); }
    effect(label) { value => print("effect label=", value); }
    return <main>
        <p>{locale}</p>
        <p>{label}</p>
        <button onClick={() => locale = messages::Locale.es}>Locale</button>
        <button onClick={() => label = "Bea π 🪿"}>Label</button>
    </main>;
}
