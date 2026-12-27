import messages from "./messages";

fn App() {
    signal input = messages::Locale.en;
    signal locale = loadLocale(input);
    return
    <p>{locale}</p>
    ;
}
