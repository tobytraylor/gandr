#!/usr/bin/env python3
"""Focused native/Wasm proof and nominal nested-record callback rejection."""
from pathlib import Path
import subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1]; OUT=ROOT/'build/nested-record-callback'; subprocess.run(['python3','scripts/build-nested-record-callback.py'],cwd=ROOT,check=True)
client=(OUT/'client.goose').read_text(); assert 'fn main() {}' in client
(OUT/'client.goose').write_text(client.replace('fn main() {}','extern fn host_test_state_frame(bytes:const u8[:]);\nexport fn test_capture_state(){var frame=to_bytes(image);host_test_state_frame(frame);}\nfn main() {}'))
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'; subprocess.run([str(tool/'bin/goosew'),str(OUT/'conformance.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'conformance.wasm')],cwd=ROOT,check=True); subprocess.run([str(tool/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(OUT/'client.wasm')],cwd=ROOT,check=True); subprocess.run(['node','tests/nested_record_callback.mjs'],cwd=ROOT,check=True)
with tempfile.TemporaryDirectory(prefix='gandr-nested-callback-') as d:
 p=Path(d); (p/'bad.gsx').write_text('''struct Address { city: string, active: bool, visits: i64 }
struct Profile { address: Address }
struct OtherAddress { city: string, active: bool, visits: i64 }
struct OtherProfile { address: OtherAddress }
fn Child<onChange: fn(Profile)>(profile: Profile) { return <button onClick={() => onChange(profile)}>Send</button>; }
fn App() { signal value: OtherProfile = OtherProfile { address: OtherAddress { city: "X", active: false, visits: 0 } }; fn receive(next: OtherProfile) { value = next; } return <Child profile={value} onChange={receive} />; }
'''); r=subprocess.run(['scripts/gsxc',str(p/'bad.gsx'),'--namespace','bad_nested_callback','--out',str(p/'out')],cwd=ROOT,capture_output=True,text=True); assert r.returncode!=0 and ('callback signature' in r.stderr or 'type does not match' in r.stderr)
print('Nested record callback native/Wasm proof passed')
