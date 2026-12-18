// Source-backed GSX integration example.
// The generated messages module is imported through the ordinary Goose package
// boundary; no i18n-specific compiler syntax is required.
import messages from "../../build/packages/i18n";

fn MessagePanel(locale: messages::Locale, name: string, count: i64) {
    return (
        <section>
            <p>{messages::welcome(locale, name)}</p>
            <p>{messages::inbox(locale, count)}</p>
        </section>
    );
}

fn App() {
    signal locale = messages::Locale.en;
    signal count = 2;
    return (
        <main>
            <button
                onClick={() => locale = messages::Locale.en}
            >English</button>
            <button
                onClick={() => locale = messages::Locale.es}
            >Español</button>
            <button onClick={() => count--}>Fewer messages</button>
            <button onClick={() => count++}>More messages</button>
            <MessagePanel locale={locale} name="Ada" count={count} />
        </main>
    );
}
