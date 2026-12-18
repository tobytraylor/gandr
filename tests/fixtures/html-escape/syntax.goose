import std;
import os;
import syntax from "../../../packages/highlight";
fn main() { var out: u8[>..] = []; syntax::code_links(out, "<&>", syntax::MARKDOWN, ""); assert(write_file("build/html-escape/syntax.html", out)); }
