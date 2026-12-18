import text from "../../packages/runtime/tasks/third_party/goose_text";
// Native fixture for the B001 source-input profile contract.
import std;
import os;
import common from "../../packages/compiler";
import common.sha256;
import profile_plan from "../../tools/verification/profile_plan";
namespace g = gs;

fn usage() { write_stderr("usage: source-input-profiles --root ROOT --id PROFILE --out PLAN.json [--validate PLAN.json] [--alias-check]\n"); exit(2); }
fn main() {
    let argv = args(); var root: g::Text = g::Text {}; var id: g::Text = g::Text {}; var out: g::Text = g::Text {}; var validate_path: g::Text = g::Text {}; var alias_check = false; var i: i64 = 1;
    while i < argv.len { if argv[i] == "--root" { if i + 1 >= argv.len { usage(); } root = g::store(argv[i + 1]); i += 2; } else if argv[i] == "--id" { if i + 1 >= argv.len { usage(); } id = g::store(argv[i + 1]); i += 2; } else if argv[i] == "--out" { if i + 1 >= argv.len { usage(); } out = g::store(argv[i + 1]); i += 2; } else if argv[i] == "--validate" { if i + 1 >= argv.len { usage(); } validate_path = g::store(argv[i + 1]); i += 2; } else if argv[i] == "--alias-check" { alias_check = true; i++; } else { usage(); } }
    if root.len == 0 || id.len == 0 { usage(); }
    if validate_path.len > 0 { var raw: u8[>..] = []; if !read_file(g::view(validate_path), raw) { write_stderr("cannot read plan for validation\n"); exit(2); } profile_plan::validate(g::view(root), raw, g::view(id)); print("PASS source-input plan validation: ", g::view(id)); return; }
    if out.len == 0 { usage(); }
    if alias_check { let root_text = g::store(g::view(root)); let root_view = g::view(root_text); var filler: u8[2048] = [0; 2048]; let filler_text = g::store(filler); let id_text = g::store(g::view(id)); let id_view = g::view(id_text); let plan = profile_plan::emit(root_view, id_view); let plan_view = g::view(plan); profile_plan::validate(root_view, plan_view, id_view); if !write_file_atomic(g::view(out), plan_view) { write_stderr("cannot write alias plan\n"); exit(2); } print("PASS source-input alias arena emit/validate: ", g::view(id)); return; }
    let plan = profile_plan::emit(g::view(root), g::view(id)); if !write_file_atomic(g::view(out), g::view(plan)) { write_stderr("cannot write plan\n"); exit(2); } print("PASS source-input plan emitted: ", g::view(id));
}
