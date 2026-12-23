import messages from "../server_enums/messages";

fn LocaleScore<score: fn(messages::Locale) -> i64>(locale: messages::Locale) {
    return
    <p>{score(locale)}</p>
    ;
}

fn App() {
    signal locale = messages::Locale.en;
    signal offset = 10;
    fn score(value: messages::Locale) -> i64 {
        return value == messages::Locale.es ? offset + 2: offset;
    }
    return (
        <main>
            <LocaleScore locale={locale} score={score} />
            <button onClick={() => locale = messages::Locale.es}>Spanish</button>
            <button onClick={() => locale = messages::Locale.en}>English</button>
            <button onClick={() => offset += 1}>Offset</button>
        </main>
    );
}
