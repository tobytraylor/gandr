import std;

struct Node { value: i64, next: Node&<u32>? }

fn main() {
    var nodes: Node[>..] = [];
    let first .= nodes.push(Node { value: 10 });
    first.next .= nodes.push(Node { value: 20 });

    let next = first.next;
    if next { print(first.value, " -> ", next.value); }
}
