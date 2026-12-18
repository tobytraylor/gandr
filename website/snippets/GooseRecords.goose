import std;

enum Visibility { Draft, Published }
struct Article { title: u8[..16], visibility: Visibility }

fn main() {
    let article = Article { title: "Gandr", visibility: Visibility.Published };
    if article.visibility == Visibility.Published { print(article.title, " is published"); }
}
