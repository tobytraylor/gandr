import text from "../packages/runtime/tasks/third_party/goose_text";
import std;
import os;
import common from "../packages/compiler";
import css_formatter from "../packages/formatting";
namespace cf = css_format;

fn usage() {
    print("Usage: gcssfmt [--check] FILE.css ... | gcssfmt [-] [--stdin-filepath PATH]");
    print("Options: --indent-width 1..8 (default 2), --tabs, --check, --help");
}
fn error(message: const u8[:]) { write_stderr(message); write_stderr("\n"); exit(2); }
fn main() {
    let argv = args(); var files: gs::Text[>..] = []; var check = false; var stdin = false; var path = gs::store("<stdin>"); var width: i64 = 2; var tabs = false; var i: i64 = 1;
    while i < argv.len { let option = argv[i]; i++;
        if option == "--help" { usage(); return; }
        if option == "--check" { check = true; }
        else if option == "--tabs" { tabs = true; }
        else if option == "-" { stdin = true; }
        else if option == "--stdin-filepath" { if i == argv.len { error("--stdin-filepath requires a path"); } path = gs::store(argv[i]); i++; stdin = true; }
        else if option == "--indent-width" { if i == argv.len { error("--indent-width requires 1..8"); } let n, ok = parse_int(argv[i]); i++; if !ok || n < 1 || n > 8 { error("--indent-width requires 1..8"); } width = n; }
        else if starts_with(option, "-") { error("unknown formatter option"); }
        else { files.push(gs::store(option)); }
    }
    if stdin && files.len > 0 { error("standard input cannot combine with files"); }
    if files.len == 0 { var input: u8[>..] = []; read_stdin(input); let out = cf::format_source(input, gs::view(path), width, tabs); if check { if input != out { print(gs::view(path)); exit(1); } } else { write_stdout(out); } return; }
    var changed = false;
    for file in files { if !ends_with(gs::view(file), ".css") { error("formatter files must have .css extension"); } var input: u8[>..] = []; if !read_file(gs::view(file), input) { error("cannot read formatter input"); } let out = cf::format_source(input, gs::view(file), width, tabs); if input != out { changed = true; if check { print(gs::view(file)); } else if !write_file_atomic(gs::view(file), out) { error("cannot atomically write formatted file"); } } }
    if check && changed { exit(1); }
}
