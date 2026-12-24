import std;

namespace conditional_helpers;

// An opaque helper stays conservative. Dependency-mask evaluation must not
// execute this call an extra time.
fn trace(value: bool) -> bool {
    print("selector");
    return value;
}
