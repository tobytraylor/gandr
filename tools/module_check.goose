// Native candidate validation runs outside the persistent development server.
import std;
import os;
import module_loader from "../packages/server/development/modules";
fn main() {
    let argv = args();
    if argv.len == 2 && argv[1] == "--help" { print("Usage: module-check LIBRARY IDENTITY SIGNED_SCHEMA"); return; }
    if argv.len != 4 { write_stderr("module-check: expected library, identity and schema\n"); exit(2); }
    let schema, ok = parse_int(argv[3]); if !ok { exit(2); }
    let slot = module_loader::load(argv[1], argv[2], schema);
    module_loader::shutdown();
    if slot <= 0 { write_stderr("module-check: incompatible native page module\n"); exit(1); }
}
