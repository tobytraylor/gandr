#!/usr/bin/env python3
"""Build the bounded keyed-record GSX example and its native oracle."""
from pathlib import Path
from example_profile import build_test_fixtures
import json
import subprocess

root = Path(__file__).resolve().parent.parent
out = root / "build/keyed_users"
tool = root / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
subprocess.run([str(root / "scripts/gsxc"), str(root / "examples/reactivity/examples/KeyedUsers.gsx"),
                "--out", str(out), "--namespace", "keyed_model"], cwd=root, check=True)
subprocess.run([str(tool / "bin/goosew"), str(out / "client.goose"), "--stdlib", str(tool / "stdlib-web"),
                "-O2", "--wasm-max-pages", "256", "-o", str(root / "build/public/solid-keyed.wasm")], cwd=root, check=True)
manifest = json.loads((out / "manifest.json").read_text())
fixture = r'''import std;
import os;
import json;
import base64;
import keyed_model;
fn main() {
    var s = keyed_model::initial();
    let argv = args();
    for i in argv.len {
        if i == 0 { continue; }
        let command = argv[i]; var split: i64 = -1;
        for c,j in command { if c == ':' { split = j; break; } }
        if split < 0 {
            let id,ok = parse_int(command); assert(ok);
            keyed_model::apply(s, id as i32);
        } else {
            let id,ok = parse_int(command[..split]); assert(ok);
            let generation,valid = parse_int(command[split+1..]); assert(valid);
            keyed_model::apply_scoped(s, id as i32, generation);
        }
        assert(keyed_model::valid(s));
    }
    var out: u8[>..] = [];
    out.append("{\"keys\":[");
    for i in keyed_model::group_len(s, 0) {
        if i > 0 { out.append(","); }
        format(out, keyed_model::group_key(s, 0, i));
    }
    out.append("],\"fields\":[");
    for i in FIELD_COUNT {
        if i > 0 { out.append(","); }
        format(out, keyed_model::read(s, i as i32));
    }
    format(out, "],\"error\":", s.list_error, ",\"html\":");
    var html: u8[>..] = []; keyed_model::html(html, s); json::format_string(out, html);
    out.append(",\"state\":\"");
    let image: keyed_model::State[1] = [s]; base64::encode(out, to_bytes(image));
    out.append("\"}"); print(out);
}
'''.replace("FIELD_COUNT", str(len(manifest["fields"])))
(out / "fixture.goose").write_text(fixture)
if build_test_fixtures():
    subprocess.run([str(root / "scripts/goose"), "build", "--debug", "-o", str(out / "fixture"),
                    str(out / "fixture.goose")], cwd=root, check=True)
