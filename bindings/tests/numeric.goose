import std;
import browser;
import browser_runtime;
namespace br = browser_runtime;
var value = probe::Probe {};
fn main() {
    let scope = br::scope(); assert(scope.status == br::OK);
    let root = probe::probe_root(scope.value); assert(root.status == br::OK); value = root.value;
    let sum = probe::Probe_call_sum(value, -1.5, 3.25); assert(sum.status == br::OK && sum.value == 1.75);
    let negated = probe::Probe_call_negate(value, true); assert(negated.status == br::OK && !negated.value);
    let next = probe::Probe_call_next(value, 4294967295); assert(next.status == br::OK && next.value == 0);
}
export fn invalid_result() -> bool { let result = probe::Probe_call_sum(value, 0.0, 1.0); return result.status == br::FAILED; }
