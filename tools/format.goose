import text from "../packages/runtime/tasks/third_party/goose_text";
import std;
import os;
import common from "../packages/compiler";
import formatter from "../packages/formatting";
namespace fm = gsx_format;
fn usage() {
    print("Usage: gsxfmt [--check] FILE.gsx ... | gsxfmt [-] [--stdin-filepath PATH]");
    print("Options: --indent-width 1..8 (default 4), --print-width 40..240 (default 80), --tabs, --check, --help");
}
fn error(message: const u8[:]) { write_stderr(message); write_stderr("\n"); exit(2); }
fn main() {
    let argv = args(); var files: gs::Text[>..] = []; var check = false; var stdin = false; var path = gs::store("<stdin>"); var width: i64 = 4; var tabs = false; var print_width: i64 = 80;
    var i: i64 = 1;
    while i < argv.len {
        let option = argv[i]; i++;
        if option == "--help" { usage(); return; }
        if option == "--check" { check = true; }
        else if option == "--tabs" { tabs = true; }
        else if option == "-" { stdin = true; }
        else if option == "--stdin-filepath" { if i == argv.len { error("--stdin-filepath requires a path"); } path = gs::store(argv[i]); i++; stdin = true; }
        else if option == "--indent-width" {
            if i == argv.len { error("--indent-width requires 1..8"); } let n, ok = parse_int(argv[i]); i++;
            if !ok || n < 1 || n > 8 { error("--indent-width requires 1..8"); } width = n;
        } else if option == "--print-width" {
            if i == argv.len { error("--print-width requires 40..240"); } let n, ok = parse_int(argv[i]); i++;
            if !ok || n < 40 || n > 240 { error("--print-width requires 40..240"); } print_width = n;
        } else if starts_with(option, "-") { error("unknown formatter option"); }
        else { files.push(gs::store(option)); }
    }
    if stdin && files.len > 0 { error("standard input cannot combine with files"); }
    if files.len == 0 {
        var input_bytes: u8[>..] = []; read_stdin(input_bytes); let out = fm::format_source(input_bytes, gs::view(path), width, tabs, print_width);
        if check { if input_bytes != out { print(gs::view(path)); exit(1); } } else { write_stdout(out); } return;
    }
    var changed = false;
    for file in files {
        if !ends_with(gs::view(file), ".gsx") { error("formatter files must have .gsx extension; use goose format for native Goose"); }
        var input_bytes: u8[>..] = []; if !read_file(gs::view(file), input_bytes) { error("cannot read formatter input"); }
        let out = fm::format_source(input_bytes, gs::view(file), width, tabs, print_width);
        if input_bytes != out { changed = true; if check { print(gs::view(file)); } else if !write_file_atomic(gs::view(file), out) { error("cannot atomically write formatted file"); } }
    }
    if check && changed { exit(1); }
}
