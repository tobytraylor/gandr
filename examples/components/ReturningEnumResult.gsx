import messages from "../server_enums/messages";

fn LocaleResult<choose: fn(messages::Locale) -> messages::Locale>(
    locale: messages::Locale
) {
    return
    <p>{choose(locale)}</p>
    ;
}

fn App() {
    signal locale = messages::Locale.en;
    signal preferSpanish = false;
    fn choose(value: messages::Locale) -> messages::Locale {
        return preferSpanish ? messages::Locale.es: value;
    }
    return (
        <main>
            <LocaleResult locale={locale} choose={choose} />
            <button onClick={() => locale = messages::Locale.es}>Spanish</button>
            <button onClick={() => locale = messages::Locale.en}>English</button>
            <button onClick={() => preferSpanish = true}>Prefer Spanish</button>
        </main>
    );
}
