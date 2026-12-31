// Minimal FTLC linkage probe. The symbol is supplied by libuv, not Goose.
extern fn uv_version() -> i64 = "uv_version";

fn main() {
    print(uv_version());
}
