import messages from "./messages";

async fn loadLocale(locale: messages::Locale) -> messages::Locale {
    return getLocale(locale);
}
