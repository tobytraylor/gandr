import text from "../packages/runtime/tasks/third_party/goose_text";
// CLI adapter for the same evidence checks used by website publication.
import std;
import os;
import common from "../packages/compiler";
import example_evidence from "../tools/verification/example_evidence";
import profile_plan from "../tools/verification/profile_plan";
fn main() {
    let argv = args();
    if argv.len != 2 { write_stderr("Usage: gexample-verify RECEIPT.json\n"); exit(2); }
    example_evidence::validate(argv[1]);
    print("example verification receipts passed");
}
