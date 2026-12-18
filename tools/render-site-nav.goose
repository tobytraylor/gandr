// Render the site's one authored navbar for native Source pages.
import std;
import os;
import site_nav_model from "../build/site-nav";

fn main() {
    let argv = args(); assert(argv.len == 2);
    let state = site_nav_model::initial(); var html: u8[>..] = [];
    site_nav_model::html(html, state);
    assert(write_file_atomic(argv[1], html));
}
