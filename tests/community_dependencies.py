#!/usr/bin/env python3
"""Qualify the pinned community primitives through Gandr's actual consumers."""
from pathlib import Path
import hashlib,json,os,subprocess
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/community-adoption';OUT.mkdir(parents=True,exist_ok=True)
def run(args,**kw):
 r=subprocess.run([str(x) for x in args],cwd=ROOT,capture_output=True,**kw)
 if r.returncode:raise AssertionError((args,r.returncode,r.stdout,r.stderr))
 return r
manifest=json.loads((ROOT/'third_party/dependencies.json').read_text())
for dependency in manifest['dependencies']:
 for name,expected in dependency['files'].items():
  assert hashlib.sha256((ROOT/dependency['path']/name).read_bytes()).hexdigest()==expected
native=OUT/'utf8';source=ROOT/'tests/fixtures/community/utf8.goose'
run([ROOT/'scripts/goose','build','--debug','-o',native,source]);observed=run([native]);(OUT/'utf8.stdout').write_bytes(observed.stdout)
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64';run([tool/'bin/goosew',source,'--stdlib',tool/'stdlib-web','-O2','-o',OUT/'utf8.wasm'])
run(['node','tests/community_dependencies.mjs'])
run([ROOT/'scripts/gsxc','--help']);run([ROOT/'scripts/gsxfmt','--help'])
# Keep exact malformed-lead offset diagnostics while replacing the validator.
bad=OUT/'invalid.gsx';bad.write_bytes(b'fn App() {\n    let a = "'+bytes([0xe2,0x82])+b'";\n}')
r=subprocess.run([str(ROOT/'scripts/gsxc'),str(bad),'--out',str(OUT/'invalid')],cwd=ROOT,capture_output=True)
assert r.returncode!=0 and b':2:14:' in r.stderr and b'source must be valid UTF-8' in r.stderr,r.stderr
r=subprocess.run([str(ROOT/'scripts/gsxfmt'),'-'],input=bad.read_bytes(),cwd=ROOT,capture_output=True)
assert r.returncode!=0 and b'source must be valid UTF-8' in r.stderr,r.stderr
run([ROOT/'scripts/gandr','--help'])
cli=ROOT/'build/gandr'
for argv,wanted in [([],b'--help\0'),(['-h'],b'--help\0'),(['--version'],b'--version\0'),(['new','path with spaces\nand newline'],b'new\0path with spaces\nand newline\0'),(['new','--','-leading-dash'],b'new\0-leading-dash\0'),(['new','a','--template=filesystem-site'],b'new\0a\0filesystem-site\0'),(['new','a','--with=ui'],b'new\0a\0minimal\0ui\0')]:
 assert run([cli,'--parse-cli',*argv]).stdout==wanted
for argv in [['--unknown'],['new'],['doctor','extra'],['--help','extra'],['--version=wrong'],['new','a','--template=unknown'],['check','a','--template=minimal'],['new','a','--template=minimal','--template=minimal'],['new','a','--with=ui','--with=ui']]:
 r=subprocess.run([str(cli),'--parse-cli',*argv],cwd=ROOT,capture_output=True);assert r.returncode==2 and r.stderr,(argv,r)
(OUT/'focused-checks.json').write_text(json.dumps({'dependencies':manifest,'nativeWasmUtf8':True,'compilerFormatterDiagnostics':True,'cliArgumentCases':16,'fullSuiteRun':False},indent=2)+'\n')
print('Community dependencies: pins, native/Wasm text, compiler/formatter diagnostics and CLI parsing passed')
