#!/usr/bin/env python3
"""Native lesson links and allowlisted source downloads; no listener."""
from pathlib import Path
import copy, hashlib, json, subprocess
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/learn-projects/host-check'
OUT.mkdir(parents=True, exist_ok=True)
archive = OUT / 'counter.zip'
archive.write_bytes(b'PK\x03\x04canonical-example-fixture')
manifest = {'format': 1, 'assets': [{'url': '/downloads/learn/counter.zip', 'file': archive.relative_to(ROOT).as_posix(), 'sha256': hashlib.sha256(archive.read_bytes()).hexdigest(), 'bytes': archive.stat().st_size}], 'lessons': [{'url': '/learn/first-component', 'examples': [{'title': 'Counter <&"', 'download': '/downloads/learn/counter.zip', 'executionClass': 'gandr-project', 'project': 'examples/getting-started/01-counter'}]}]}
(OUT / 'probe.goose').write_text('''import std;
import os;
import sha256 from "../../../packages/compiler";
import docs_navigation from "../../../website/host";
import docs_navigation.learn_examples;
extern fn checked_replies() -> i32;
fn main() {
    var raw: u8[>..] = []; assert(read_file(args()[1], raw)); learn_examples::load_manifest(raw);
    var out: u8[>..] = [];
    learn_examples::decorate(out, "<article class=\\"docs-content\\"><h1>First</h1></article><aside>Outline</aside>", "/learn/first-component/");
    assert(find(out, "Download Counter &lt;&amp;&quot;") >= 0);
    assert(find(out, "</section></article><aside>Outline</aside>") >= 0);
    assert(find(out, "examples/getting-started/01-counter") >= 0);
    out.clear(); learn_examples::decorate(out, "<article>Other</article>", "/reference"); assert(out == "<article>Other</article>");
    assert(!learn_examples::handle(7, "/downloads/learn/../counter.zip"));
    assert(!learn_examples::handle(7, "/downloads/learn/missing.zip")); assert(checked_replies() == 0);
    assert(learn_examples::handle(7, "/downloads/learn/counter.zip")); assert(checked_replies() == 1);
    print("PASS Learn exact download, escaped links and native article integration");
}
''')
(OUT / 'probe.build').write_text('c_sources=["host.c"];\n')
(OUT / 'host.c').write_text('''#include <stdint.h>
#include <stdbool.h>
#include <assert.h>
#include <string.h>
typedef struct { const uint8_t *data; int64_t len; } Bytes;
static int replies;
bool r_reply_type(int64_t id,int32_t status,int32_t mime,Bytes body) {
 assert(id==7 && status==200 && mime==5);
 const char expected[]="PK\\003\\004canonical-example-fixture";
 assert(body.len==sizeof(expected)-1 && memcmp(body.data,expected,body.len)==0);
 replies++; return true;
}
int32_t checked_replies(void) { return replies; }
''')
def run(command, name):
    result = subprocess.run(command, cwd=ROOT, capture_output=True, text=True)
    (OUT / name).write_text(result.stdout + result.stderr)
    return result
build = run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(OUT / 'probe'), str(OUT / 'probe.goose')], 'build.log')
assert build.returncode == 0, build.stdout + build.stderr
valid = OUT / 'valid.json'; valid.write_text(json.dumps(manifest))
result = run([str(OUT / 'probe'), str(valid)], 'valid.log')
assert result.returncode == 0, result.stdout + result.stderr
print(result.stdout, end='')
bad = {}
item=copy.deepcopy(manifest); item['assets'][0]['sha256']='0'*64; bad['hash']=item
item=copy.deepcopy(manifest); item['assets'][0]['bytes']+=1; bad['size']=item
item=copy.deepcopy(manifest); item['assets'][0]['file']='build/learn-projects/../counter.zip'; bad['path']=item
item=copy.deepcopy(manifest); item['assets'].append(item['assets'][0]); bad['duplicate-asset']=item
item=copy.deepcopy(manifest); item['lessons'].append(item['lessons'][0]); bad['duplicate-lesson']=item
item=copy.deepcopy(manifest); item['lessons'][0]['examples'][0]['download']='/downloads/learn/missing.zip'; bad['unlisted']=item
item=copy.deepcopy(manifest); item['format']=2; bad['version']=item
for name,data in bad.items():
    path=OUT/(name+'.json'); path.write_text(json.dumps(data))
    result=run([str(OUT/'probe'),str(path)],name+'.log'); assert result.returncode!=0,name
print('PASS Learn rejects stale hashes, sizes, traversal, duplicates and unlisted downloads')
