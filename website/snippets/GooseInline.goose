import std;

fn main() {
    {
        var labels: u8[][>..] = [];
        for index in 3 { labels.push(str("page-", index)); }
        print(labels);
    }
    print("scope finished");
}
