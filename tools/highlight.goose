import text from "../packages/runtime/tasks/third_party/goose_text";
// Standalone HTML-fragment highlighter. No Markdown-to-HTML document rendering.
import std;
import os;
import syntax from "../packages/highlight";
fn main() {
    let argv = args();
    if argv.len != 3 {
        write_stderr("Usage: highlight LANGUAGE SOURCE_FILE\nLanguages: goose, gsx, markdown; unknown languages are escaped plain text.\n");
        exit(1);
    }
    var source: u8[>..] = []; var html: u8[>..] = [];
    if !read_file(argv[2], source) { write_stderr("Cannot read source file\n"); exit(1); }
    syntax::code(html, source, syntax::language(argv[1]));
    write_stdout(html);
}
