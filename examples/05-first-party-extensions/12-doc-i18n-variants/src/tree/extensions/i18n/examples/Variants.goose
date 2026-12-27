import std;
import messages from "../../../build/packages/i18n";

fn main() {
    let english = messages::Locale.en;
    let spanish = messages::Locale.es;

    print(messages::inbox(english, 0));
    print(messages::inbox(english, 1));
    print(messages::inbox(english, -1));
    print(messages::inbox(english, 2));
    print(messages::inbox(spanish, 1000000));
    print(messages::member_status(english, "admin"));
    print(messages::member_status(spanish, "member"));
}
