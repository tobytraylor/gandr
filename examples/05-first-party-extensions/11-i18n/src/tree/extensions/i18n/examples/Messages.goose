import std;
import messages from "../../../build/packages/i18n";

fn main() {
    let english = messages::Locale.en;
    let spanish = messages::Locale.es;

    print(messages::ready(english));
    print(messages::welcome(english, "Ada"));
    print(messages::welcome(spanish, "Ada"));
    print(messages::item_count(english, 3));
    print(messages::item_count(spanish, 3));
    print(messages::summary(spanish, "Ada", 3));
}
