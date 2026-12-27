// Native SDK selection and installation. Application/library resolution stays
// with Goose; this command selects an immutable matched Gandr tool bundle.
import std;
import os;
import sha256 from "../compiler";
import json;
extern fn gandr_exec(command: const u8[:], length: i64) -> i32;
extern fn gandr_is_symlink(path: const u8[:], length: i64) -> i32;
extern fn gandr_sdk_path(path: const u8[:], out: u8[:]) -> i64;
extern fn gandr_sdk_temp(parent: const u8[:], out: u8[:]) -> i64;
var home:        u8[>..] = [];
var transaction: u8[>..] = [];
fn quoted(out: u8[>..]&, value: const u8[:]) { out.push('\''); for c in value { if c == '\'' { out.append("'\\''"); } else { out.push(c); } } out.push('\''); }
fn cleanup() { if transaction.len == 0 { return; } var c: u8[>..] = []; c.append("rm -rf -- "); quoted(c, transaction); gandr_exec(c, c.len); }
fn fail(message: const u8[:]) { cleanup(); write_stderr(str("gandr sdk: ", message, "\n")); exit(1); }
fn run(command: const u8[:]) { if gandr_exec(command, command.len) != 0 { fail("command failed; the previous SDK and project pin are retained"); } }
fn version_ok(value: const u8[:]) -> bool { if value.len == 0 || value.len > 96 || value[0] < '0' || value[0] > '9' { return false; } for c in value { if !((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '.' || c == '-') { return false; } } return find(value, "..") < 0; }
fn trim_metadata(value: const u8[:]) -> u8[>..] { var end = value.len; while end > 0 && (value[end - 1] == '\n' || value[end - 1] == '\r' || value[end - 1] == ' ') { end--; } var out: u8[>..] = []; out.append(value[..end]); return out; }
fn small(path: const u8[:]) -> u8[>..] { var out: u8[>..] = []; if read_file(path, 0, 1048577, out) < 0 || out.len > 1048576 { fail(str("cannot read bounded metadata: ", path)); } return out; }
fn text_file(path: const u8[:]) -> u8[>..] { let raw = small(path); return trim_metadata(raw); }
fn no_links(path: const u8[:]) { for c, i in path { if c == '/' && i > 0 && gandr_is_symlink(path[..i], i) != 0 { fail("managed paths must not contain symlinks"); } } if gandr_is_symlink(path, path.len) != 0 { fail("managed paths must not be symlinks"); } }
fn ensure(path: const u8[:]) { no_links(path); for c, i in path { if c == '/' && i > 0 && !is_dir(path[..i]) && !make_dir(path[..i]) { fail("cannot create SDK directory"); } } if !is_dir(path) && !make_dir(path) { fail("cannot create SDK directory"); } }
fn absolute(path: const u8[:]) -> u8[>..] { var buffer: u8[8192] = [0; 8192]; let count = gandr_sdk_path(path, buffer); if count <= 0 { fail(str("directory does not exist: ", path)); } var out: u8[>..] = []; out.append(buffer[..count]); return out; }
fn parent(path: const u8[:]) -> u8[>..] { var last: i64 = 0; for c, i in path { if c == '/' { last = i; } } var out: u8[>..] = []; out.append(if last == 0 { "/" } else { path[..last] }); return out; }
fn safe_relative(path: const u8[:]) -> bool { if path.len == 0 || path[0] == '/' || find(path, "\\") >= 0 { return false; } var start: i64 = 0; for c, i in path { if c < 32 || c == 127 { return false; } if c == '/' { if path[start..i] == ".." || path[start..i] == "." { return false; } start = i + 1; } } return path[start..] != ".." && path[start..] != "."; }
fn bundle(version: const u8[:]) -> u8[>..] { if !version_ok(version) { fail("invalid SDK version"); } return str(home, "/versions/", version); }
fn installed(version: const u8[:]) { let root = bundle(version); no_links(root); if !file_exists(str(root, "/gandr")) || text_file(str(root, "/VERSION")) != version { fail(str("SDK is not installed: ", version, "; run gandr sdk install VERSION")); } }
fn base_url() -> u8[>..] { var url: u8[>..] = []; if !env("GANDR_DIST_URL", url) || url.len == 0 { url.append(text_file(str(home, "/source"))); } while url.len > 0 && url[url.len - 1] == '/' { url.pop(); } if !(starts_with(url, "https://") || starts_with(url, "file:///") || starts_with(url, "http://127.0.0.1:") || starts_with(url, "http://localhost:")) { fail("distribution URL requires HTTPS or an explicit local source"); } for c in url { if c < 32 || c == 127 { fail("invalid distribution URL"); } } return url; }
fn github_base(url: const u8[:]) -> bool { return starts_with(url, "https://github.com/") && ends_with(url, "/releases/download"); }
fn fetch(url: const u8[:], destination: const u8[:]) {
    var c: u8[>..] = []; c.append("curl --fail --silent --show-error --location --connect-timeout 15 --max-time 180 --max-filesize 134217728 --proto '=https,http,file' --output "); quoted(c, destination); c.append(" -- "); quoted(c, url);
    let prefix = "https://github.com/"; let marker = "/releases/download/";
    let at = if starts_with(url, prefix) { find(url[prefix.len..], marker) } else { -1 };
    if at < 0 { run(c); return; }
    c.append(" 2>/dev/null"); if gandr_exec(c, c.len) == 0 { return; }
    let repo = url[prefix.len..prefix.len + at]; let release = url[prefix.len + at + marker.len..]; let slash = find(release, "/");
    if slash <= 0 { fail("invalid GitHub release URL"); }
    let tag = release[..slash]; let asset = release[slash + 1..];
    if (tag != "beta" && !version_ok(tag)) || (asset != "latest" && asset != "SHA256SUMS" && asset != "gandr-linux-x86_64.tar.gz") { fail("invalid GitHub SDK asset URL"); }
    c.clear(); c.append("gh release download "); quoted(c, tag); c.append(" --repo "); quoted(c, repo); c.append(" --pattern "); quoted(c, asset); c.append(" --output "); quoted(c, destination); c.append(" --clobber");
    if gandr_exec(c, c.len) != 0 { fail("GitHub download failed; private repositories require gh auth login and repository access"); }
}
fn begin() { ensure(str(home, "/.staging")); var out: u8[8192] = [0; 8192]; let n = gandr_sdk_temp(str(home, "/.staging"), out); if n <= 0 { fail("cannot create SDK transaction"); } transaction.append(out[..n]); }
fn checksum(value: const u8[:]) -> bool { if value.len != 64 { return false; } for c in value { if !((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')) { return false; } } return true; }
fn verify(root: const u8[:], version: const u8[:]) {
    if text_file(str(root, "/VERSION")) != version { fail("archive SDK version differs from requested version"); }
    let raw = small(str(root, "/manifest.json")); var nodes: json::Node[>..] = []; var scratch: u8[>..] = []; let doc, error = json::parse(raw, nodes, scratch); if error.len > 0 { fail("invalid SDK manifest"); }
    let platform, ok = json::as_string(json::member(doc, "platform")); if !ok || platform != "linux-x86_64" { fail("SDK platform mismatch"); }
    let files = json::member(doc, "files"); guard files else { fail("SDK manifest has no files"); return; }
    var item = files.first; var count: i64 = 0;
    while item { count++; if count > 4096 || !safe_relative(item.key) { fail("invalid SDK manifest path"); } let expected, ok = json::as_string(json::member(item, "sha256")); if !ok || !checksum(expected) { fail("invalid SDK file hash"); } let path = str(root, "/", item.key); no_links(path); var bytes: u8[>..] = []; if !read_file(path, bytes) || bytes.len > 134217728 || sha256::hex(bytes) != expected { fail(str("SDK file hash mismatch: ", item.key)); } item .= item.next; }
    if count == 0 || !file_exists(str(root, "/bin/sdk-manager")) || !file_exists(str(root, "/sdk-shim")) || !file_exists(str(root, "/gandr")) { fail("incomplete SDK archive"); }
}
fn install(requested: const u8[:]) -> u8[>..] {
    begin(); let base = base_url(); var version: u8[>..] = []; version.append(requested);
    if version == "latest" { fetch(str(base, if github_base(base) { "/beta/latest" } else { "/latest" }), str(transaction, "/latest")); version.clear(); version.append(text_file(str(transaction, "/latest"))); }
    let target = bundle(version); fetch(str(base, "/", version, "/SHA256SUMS"), str(transaction, "/SHA256SUMS")); let sums = text_file(str(transaction, "/SHA256SUMS"));
    if sums.len != 64 + 2 + 25 || !checksum(sums[..64]) || sums[64..] != "  gandr-linux-x86_64.tar.gz" { fail("invalid archive checksum metadata"); }
    let expected = sums[..64]; ensure(str(home, "/versions")); ensure(str(home, "/receipts"));
    if is_dir(target) { if text_file(str(home, "/receipts/", version)) != expected { fail("installed SDK version has different archive bytes; refusing replacement"); } verify(target, version); cleanup(); return version; }
    let archive = str(transaction, "/sdk.tar.gz"); fetch(str(base, "/", version, "/gandr-linux-x86_64.tar.gz"), archive); var bytes: u8[>..] = []; if read_file(archive, 0, 134217729, bytes) < 0 || bytes.len > 134217728 || sha256::hex(bytes) != expected { fail("archive checksum mismatch"); }
    var c: u8[>..] = []; c.append("tar -tzf "); quoted(c, archive); c.append(" > "); quoted(c, str(transaction, "/names")); run(c); let names = small(str(transaction, "/names")); var start: i64 = 0;
    for ch, i in names { if ch == '\n' { let name = names[start..i]; if name != "sdk/" && (!starts_with(name, "sdk/") || !safe_relative(name)) { fail("archive contains an unsafe path"); } start = i + 1; } }
    c.clear(); c.append("tar -tvzf "); quoted(c, archive); c.append(" > "); quoted(c, str(transaction, "/types")); run(c); let types = small(str(transaction, "/types")); var line = true; for ch in types { if line && ch != '-' && ch != 'd' { fail("archive links and special files are not supported"); } line = ch == '\n'; }
    c.clear(); c.append("tar --extract --gzip --no-same-owner --no-same-permissions --file "); quoted(c, archive); c.append(" --directory "); quoted(c, transaction); run(c); let source = str(transaction, "/sdk"); verify(source, version);
    if !rename_file(source, target) { fail("cannot publish SDK; version may already exist"); }
    if !write_file_atomic(str(home, "/receipts/", version), str(expected, "\n")) { fail("cannot write SDK receipt"); } cleanup(); return version;
}
fn selected(start: const u8[:]) -> u8[>..] { var dir = absolute(start); loop { let pin = str(dir, "/.gandr-version"); if file_exists(pin) { return text_file(pin); } if dir == "/" { break; } let next = parent(dir); dir.clear(); dir.append(next); } return text_file(str(home, "/default")); }
fn main() {
    let argv = args();
    if argv.len < 2 || (argv.len == 2 && argv[1] == "--help") { print("Usage: gandr sdk install VERSION | use VERSION [DIRECTORY] | update [VERSION] | current | list"); return; }
    if !env("GANDR_HOME", home) || home.len == 0 || home[0] != '/' { fail("launcher must provide an absolute GANDR_HOME"); } no_links(home);
    let command = argv[1];
    if command == "--resolve" {
        var start: u8[>..] = []; start.append(".");
        if argv.len > 3 && (argv[2] == "check" || argv[2] == "build" || argv[2] == "plan" || argv[2] == "export" || argv[2] == "dev") {
            var i: i64 = 3;
            while i < argv.len {
                if argv[i] == "--watch" || starts_with(argv[i], "--diagnostics=") { i++; continue; }
                if argv[i] == "--diagnostics" { i += 2; continue; }
                if argv[i] == "--" { if i + 1 < argv.len { start.clear(); start.append(argv[i + 1]); } break; }
                start.clear(); start.append(argv[i]); break;
            }
        }
        let version = selected(start); installed(version); print(bundle(version)); return;
    }
    if command == "current" && argv.len == 2 { let version = selected("."); installed(version); print(version); return; }
    if command == "list" && argv.len == 2 { var entries: u8[>..] = []; if !list_dir(str(home, "/versions"), entries) { fail("cannot list installed SDKs"); } write_stdout(entries); return; }
    if command == "use" && (argv.len == 3 || argv.len == 4) { installed(argv[2]); let dir = absolute(if argv.len == 4 { argv[3] } else { "." }); if !write_file_atomic(str(dir, "/.gandr-version"), str(argv[2], "\n")) { fail("cannot write project SDK pin"); } print("Selected ", argv[2], " in ", dir); return; }
    if (command == "install" && argv.len == 3) || (command == "update" && (argv.len == 2 || argv.len == 3)) { let version = install(if argv.len == 3 { argv[2] } else { "latest" }); if command == "update" || !file_exists(str(home, "/default")) { if !write_file_atomic(str(home, "/default"), str(version, "\n")) { fail("cannot select default SDK"); } } print("Installed ", version, if command == "update" { "; default updated, project pins unchanged" } else { "" }); return; }
    fail("usage: gandr sdk install VERSION | use VERSION [DIRECTORY] | update [VERSION] | current | list");
}
