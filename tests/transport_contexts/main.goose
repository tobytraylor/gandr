// B366: two explicit transport contexts with independent owner threads.
extern fn transport_context_probe() -> i32;

fn main() {
    assert(transport_context_probe() == 0);
    print("PASS explicit transport contexts");
}
