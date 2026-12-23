import messages from "./messages";

fn LocaleLabel() from (locale: messages::Locale) {
    return <p>{locale}</p>;
}

fn LocaleProvider(locale: messages::Locale, children: Children) {
    return <section>{children}</section>;
}

fn App() {
    signal locale = messages::Locale.en;
    return <main>
        <LocaleProvider locale={locale}>
            <LocaleLabel />
        </LocaleProvider>
        <button onClick={() => locale = messages::Locale.es}>Update</button>
    </main>;
}
