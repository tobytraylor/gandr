import std;

fn sum(values: const i64[:]) -> i64 {
    var total = 0;
    for value in values { total += value; }
    return total;
}

fn main() {
    let fixed: i64[3] = [2, 3, 5];
    var small: i64[..4] = [];
    var grown: i64[>..] = [];
    for value in fixed {
        small.push(value);
        grown.push(value * 2);
    }
    let view = grown[0..3];
    print(small.len, " of ", small.cap, "; sum=", sum(view));
}
