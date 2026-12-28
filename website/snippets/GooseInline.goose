// This example intentionally fails to compile at the final print.
import std;

fn main() {
    {
        var labels: u8[][>..] = [];
        for index in 3 { labels.push(str("page-", index)); }
        print(labels);
    }
    print(labels); // Error: labels is out of scope here.
}
