#!/usr/bin/env python3
"""Prove preview-data composition without importing conflicting app packages."""
from pathlib import Path
import argparse,json,os,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/isolated-preview-checks';OUT.mkdir(exist_ok=True)
parser=argparse.ArgumentParser();parser.add_argument('--prepared',action='store_true');parser.add_argument('--documentation',type=Path);options=parser.parse_args()
pinned=ROOT/'build/dec25-release/project-root-fix/sdk-candidate'
SDK=Path(os.environ.get('GANDR_LEARN_SDK',pinned if pinned.is_dir() else ROOT/'build/tool-dist')).resolve()
if not options.prepared:
 result=subprocess.run(['python3',ROOT/'scripts/build-isolated-previews.py','--sdk',SDK],cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
 (OUT/'prepare.log').write_bytes(result.stdout);assert result.returncode==0,result.stdout.decode()
manifest_path=ROOT/'build/isolated-previews/manifest.json';manifest=json.loads(manifest_path.read_text())
(OUT/'probe.goose').write_text('''import std; import os;
import sha256 from "../../packages/compiler";
import docs_navigation from "../../website/host";
import docs_navigation.isolated_previews;
extern fn last_reply(out:u8[>..]&);
fn main() {
    isolated_previews::load_assets();
    var html:u8[>..]=[];
    assert(!isolated_previews::handle(1,"/demos/unknown"));
    assert(isolated_previews::handle(1,"/demos/i18n")); last_reply(html);
    assert(find(html,"Hello, Ada!")>=0 && find(html,"2 messages")>=0 && find(html,"/_previews/i18n/client.wasm")>=0);
    html.clear(); assert(isolated_previews::handle(1,"/demos/enum-callback")); last_reply(html);
    assert(find(html,"Hello, Ada!")>=0 && find(html,"/_previews/enum-callback/client.wasm")>=0);
    html.clear(); assert(isolated_previews::handle(1,"/demos/record-text-arguments/")); last_reply(html);
    assert(find(html,">3</span>")>=0 && find(html,"/_previews/record-text-arguments/client.wasm")>=0);
    if args().len>1 {
        html.clear(); assert(isolated_previews::handle(1,"/_docs/previews/first-counter")); last_reply(html);
        assert(find(html,"Clicked <span data-gs-text=\\"0\\">0</span> times")>=0 && find(html,"/_docs/previews/first-counter/client.wasm")>=0);
        html.clear(); assert(isolated_previews::handle(1,"/_docs/previews/first-counter/client.wasm")); last_reply(html);
        let header:u8[8]=[0,97,115,109,1,0,0,0]; assert(html.len>=8 && html[..8]==header);
    }
    print("PASS native checked previews compose without app package imports");
}
''')
(OUT/'probe.build').write_text('c_sources=["reply.c"];\n')
(OUT/'reply.c').write_text('''#include "goose.h"
#include <stdbool.h>
#include <stdint.h>
#include <assert.h>
#include <string.h>
typedef struct {const uint8_t *data;int64_t len;} Bytes;
static uint8_t buffer[131072];static int64_t length;
bool r_reply_type(int64_t id,int32_t status,int32_t mime,Bytes body){assert(id==1&&status==200&&(mime==1||mime==3)&&body.len>0&&body.len<sizeof buffer);length=body.len;memcpy(buffer,body.data,length);return true;}
void last_reply(gs_rref out){gs_bld_append(out,buffer,length);}
''')
def run(args,cwd,log):
 r=subprocess.run([str(v) for v in args],cwd=cwd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
 (OUT/log).write_bytes(r.stdout);return r
r=run([ROOT/'scripts/goose','build','--debug','-o',OUT/'probe',OUT/'probe.goose'],ROOT,'build.log');assert r.returncode==0,r.stdout.decode()
with tempfile.TemporaryDirectory(prefix='data-',dir=OUT) as temp:
 work=Path(temp);payloads={str(manifest_path.relative_to(ROOT)):manifest_path.read_bytes()}
 for preview in manifest['previews']:
  for record in preview['sources']:payloads[record['path']]=(ROOT/record['path']).read_bytes()
  for record in preview['assets'].values():payloads[record['file']]=(ROOT/record['file']).read_bytes()
 documentation=json.loads(options.documentation.read_text()) if options.documentation else {'version':1,'previews':{}}
 for slug,preview in documentation['previews'].items():
  payloads[preview['source']]=(ROOT/preview['source']).read_bytes()
  for record in preview['assets'].values():
   data=(ROOT/record['file']).read_bytes()
   record['file']='build/doc-examples/preview-assets/'+slug+'/'+Path(record['file']).name
   payloads[record['file']]=data
 payloads['build/doc-examples/snippets.json']=(json.dumps(documentation)+'\n').encode()
 def restore():
  for relative,data in payloads.items():
   path=work/relative;path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(data)
 probe=[OUT/'probe',*(['--documentation'] if options.documentation else [])]
 restore();r=run(probe,work,'valid.log');assert r.returncode==0,r.stdout.decode();print(r.stdout.decode(),end='')
 for kind in ['body','state','wasm','source']:
  restore();preview=manifest['previews'][0]
  path=work/(preview['sources'][0]['path'] if kind=='source' else preview['assets'][kind]['file'])
  data=bytearray(path.read_bytes());data[-1]^=1;path.write_bytes(data)
  r=run(probe,work,kind+'-corrupt.log');assert r.returncode!=0,kind
print('PASS stale source, HTML, state and Wasm reject before preview publication')
