import messages from "./messages";

server async fn getLocale(locale: messages::Locale) -> messages::Locale {
    return locale;
}
