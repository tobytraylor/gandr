import std;

fn each_pair<T, F>(xs: T[:]) {
    for i in 0..xs.len - 1 { F(xs[i], xs[i + 1]); }
}

fn first_gap(xs: i64[:]) -> i64 {
    each_pair(xs) { a, b => if b - a > 1 { return a; } };
    return -1;
}

fn main() {
    var values: i64[>..] = [1, 2, 5];
    print(first_gap(values));
}
