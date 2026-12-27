import std;

fn twice(value: i64) -> i64 { value * 2 }

fn main() {
    let answer = twice(21);
    var count = 0;
    count += 1;
    print("answer=", answer, " count=", count);
}
