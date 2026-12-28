#!/usr/bin/env python3
"""Shared demo asset responses survive removal of the legacy application."""
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/demo-assets-proof';OUT.mkdir(parents=True,exist_ok=True)
(OUT/'host.c').write_text('''#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <assert.h>
typedef struct{const uint8_t*data;int64_t len;} Bytes;
static uint8_t bytes[1048576];static int64_t size;
bool r_reply_type(int64_t id,int32_t status,int32_t mime,Bytes body){assert(id==1&&status==200&&(mime==2||mime==4)&&body.len>0&&body.len<sizeof bytes);size=body.len;memcpy(bytes,body.data,size);return true;}
bool same_body(Bytes expected){return expected.len==size&&memcmp(bytes,expected.data,size)==0;}
''')
(OUT/'probe.build').write_text('c_sources = ["host.c"];\n')
rows=[('/customer.css','website/host/demo-assets/customer.css')]+[('/vendor/'+n,'packages/browser/vendor/'+n) for n in ['runtime.js','memory.js','float.js','math.js']]
body='\n'.join('{var b:u8[>..]=[];assert(read_file("'+p+'",b));assert(assets::handle(1,"'+u+'"));assert(same_body(b));}' for u,p in rows)
(OUT/'probe.goose').write_text('import std;import os;import demo_assets from "../../website/host";namespace assets=demo_assets;extern fn same_body(bytes:const u8[:])->bool;fn main(){assets::load_assets();'+body+'assert(!assets::handle(1,"/customers"));print("PASS shared demo CSS/vendor bytes, independent of retired applications");}\n')
subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(OUT/'probe'),str(OUT/'probe.goose')],cwd=ROOT,check=True)
subprocess.run([str(OUT/'probe')],cwd=ROOT,check=True)
