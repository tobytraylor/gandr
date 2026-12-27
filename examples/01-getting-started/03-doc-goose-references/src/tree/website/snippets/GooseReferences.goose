import std;

struct Entry { value: i64 }

fn main() {
    var entries: Entry[>..] = [];
    let first .= entries.push(Entry { value: 1 });
    for value in 2..10 { entries.push(Entry { value: value }); }
    first.value += 10;
    print(entries[0].value);
}
