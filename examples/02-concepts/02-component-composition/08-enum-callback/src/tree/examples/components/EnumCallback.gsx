import messages from "../../build/packages/i18n";

fn LocalePicker<onLocale: fn(messages::Locale)>(
    locale: messages::Locale
) {
    return (
        <button
            onClick={() => onLocale(messages::Locale.es)}
        >{messages::welcome(locale, "Ada")}</button>
    );
}

fn App() {
    signal locale = messages::Locale.en;
    fn setLocale(next: messages::Locale) { locale = next; }
    return (
        <main>
            <LocalePicker locale={locale} onLocale={setLocale} />
            <button
                onClick={() => locale = messages::Locale.en}
            >English</button>
        </main>
    );
}
