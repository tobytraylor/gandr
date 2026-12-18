import std;

fn greeting(name: const u8[:]) -> u8[>..] {
    var result: u8[>..] = [];
    result.append("Hello, "); result.append(name); result.append("!");
    return result;
}

fn main() { print(greeting("Ada")); }
