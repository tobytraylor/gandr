// Source-backed project template copier used by the Goose CLI.
//
// The caller supplies the checkout/bundle template root and destination.  The
// file list is deliberately explicit: generated build output, symlinks and
// unrelated repository files can never enter a consumer project.
import std;
import os;
namespace scaffolding;

// Shared by public flags, the questionnaire and the actual copier.
fn valid_selection(template: const u8[:], extension: const u8[:]) -> bool {
    return (template == "minimal" || template == "filesystem-site") &&
        (extension.len == 0 || (template == "minimal" && extension == "ui"));
}

fn mkdirs(path: const u8[:]) -> bool {
    var start: i64 = 0;
    for c, i in path {
        if c == '/' && i > 0 {
            if !is_dir(path[..i]) && !make_dir(path[..i]) { return false; }
            start = i + 1;
        }
    }
    if path.len > start && !is_dir(path) && !make_dir(path) { return false; }
    return is_dir(path);
}

fn required(source_root: const u8[:], relative: const u8[:]) -> bool {
    var path: u8[>..] = [];
    format(path, source_root, "/", relative);
    return file_exists(path) && !is_dir(path);
}

fn copy_one(source_root: const u8[:], destination: const u8[:], relative: const u8[:]) -> bool {
    var source: u8[>..] = []; var target: u8[>..] = [];
    format(source, source_root, "/", relative);
    format(target, destination, "/", relative);
    var bytes: u8[>..] = [];
    if !read_file(source, bytes) { return false; }
    var slash: i64 = 0;
    for c, i in relative { if c == '/' { slash = i + 1; } }
    if slash > 0 {
        var directory: u8[>..] = [];
        format(directory, destination, "/", relative[..slash - 1]);
        if !mkdirs(directory) { return false; }
    } else if !is_dir(destination) && !mkdirs(destination) { return false; }
    return write_file_atomic(target, bytes);
}

fn empty_destination(destination: const u8[:]) -> bool {
    if file_exists(destination) && !is_dir(destination) { return false; }
    if !is_dir(destination) { return true; }
    var entries: u8[>..] = [];
    if !list_dir(destination, entries) { return false; }
    return entries.len == 0;
}

fn minimal(source_root: const u8[:], destination: const u8[:]) -> bool {
    let files = ["build.goose", "README.md", ".gitignore", "src/App.gsx", "src/helpers/math.goose"];
    for relative in files { if !required(source_root, relative) { return false; } }
    if !empty_destination(destination) { return false; }
    for relative in files { if !copy_one(source_root, destination, relative) { return false; } }
    return true;
}

fn filesystem_site(source_root: const u8[:], destination: const u8[:]) -> bool {
    let files = [
        "build.goose", "README.md", "app.css", "components.gsx",
        "routes/index.gsx", "routes/about.gsx", "routes/blog/(blog).gsx",
        "routes/counter.gsx", "routes/learn.gsx", "routes/learn/(learn).gsx",
        "routes/learn/counter.gsx", "routes/learn/article.gsx",
        "routes/learn/article/(article).md",
    ];
    for relative in files { if !required(source_root, relative) { return false; } }
    if !empty_destination(destination) { return false; }
    for relative in files { if !copy_one(source_root, destination, relative) { return false; } }
    return true;
}

fn ui_extension(extension_root: const u8[:], destination: const u8[:]) -> bool {
    let files = ["src/App.gsx", "src/ui.gsx", "app.css", "README.md"];
    for relative in files { if !required(extension_root, relative) { return false; } }
    for relative in files { if !copy_one(extension_root, destination, relative) { return false; } }
    return true;
}

// Validate the overlay before copying the base. The caller supplies an empty
// destination; this prevents a failed optional selection from leaving a
// partial project behind.
fn copy_template_with(template: const u8[:], source_root: const u8[:], destination: const u8[:], extension_root: const u8[:], extension: const u8[:]) -> bool {
    if extension.len == 0 || !valid_selection(template, extension) { return false; }
    let extension_files = ["src/App.gsx", "src/ui.gsx", "app.css", "README.md"];
    for relative in extension_files { if !required(extension_root, relative) { return false; } }
    if !copy_template(template, source_root, destination) { return false; }
    return ui_extension(extension_root, destination);
}

// Returns false before writing for an unknown template, missing source tree or
// non-empty destination.  The CLI supplies the matching canonical template
// root: `minimal` or `filesystem-site`.
fn copy_template(template: const u8[:], source_root: const u8[:], destination: const u8[:]) -> bool {
    if template == "minimal" { return minimal(source_root, destination); }
    if template == "filesystem-site" { return filesystem_site(source_root, destination); }
    return false;
}
