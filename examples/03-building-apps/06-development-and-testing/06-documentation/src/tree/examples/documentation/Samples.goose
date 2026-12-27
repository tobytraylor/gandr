// This source demonstrates checked documentation comments, not a browser UI.
import std;

/// A documentation example can exercise familiar Goose function syntax.
/// ```goose {"id":"comment-function","mode":"run"}
/// import std;
/// fn doubled(value: i64) -> i64 { value * 2 }
/// fn main() { print(doubled(21)); }
/// ```
/// ```output
/// 42
/// ```
/**
 * A derived signal is read-only. This intentionally fails in the GSX compiler.
 * ```gsx {"id":"comment-readonly","mode":"reject","diagnostic":"read-only"}
 * fn App() {
 *     signal count = 1;
 *     signal doubled = count * 2;
 *     return (<button onClick={() => doubled++}>{doubled}</button>);
 * }
 * ```
 */
fn main() { print("Run scripts/test-doc-examples.py to execute these comments."); }
