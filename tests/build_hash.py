#!/usr/bin/env python3
"""Native build hashes retain exact identities with accelerated/portable dispatch."""
from pathlib import Path
import hashlib
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/build-hash'
OUT.mkdir(parents=True, exist_ok=True)
probe = OUT / 'probe.goose'
probe.write_text('''import std;
import os;
import hash from "../../packages/cli/third_party/goose_hash";
import build_hash from "../../packages/cli/build_hash";
import sha256 from "../../packages/compiler";
fn main() {
    let argv=args();
    print("accelerated=",hash::sha_instructions());
    for file in argv[1..] {
        var bytes:u8[>..]=[]; assert(read_file(file,bytes));
        let digest=build_hash::hex(bytes);
        assert(digest==sha256::hex(bytes));
        print(digest);
        // Buffer offsets must not depend on alignment at the FFI boundary.
        var unaligned:u8[>..]=[]; unaligned.push(0); unaligned.append(bytes);
        assert(build_hash::hex(unaligned[1..])==digest);
    }
}
''')
binary = OUT / 'probe'
result = subprocess.run([str(ROOT/'scripts/goose'), 'build', '--debug', '-o', str(binary), str(probe)], cwd=ROOT, text=True, capture_output=True)
(OUT/'compile.log').write_text(result.stdout+result.stderr)
assert result.returncode == 0, result.stderr
cases = [b'', b'abc'] + [bytes((i*37+11) % 256 for i in range(n)) for n in (55,56,63,64,65,127,128,129,1048576)]
files = []
for i, value in enumerate(cases):
    file=OUT/f'input-{i}.bin'; file.write_bytes(value); files.append(str(file))
expected = [hashlib.sha256(value).hexdigest() for value in cases]
dispatch = {}
for mode in ('auto', 'portable'):
    env = dict(os.environ)
    env['GOOSE_HASH_PORTABLE'] = '1' if mode == 'portable' else '0'
    result = subprocess.run([str(binary), *files], cwd=ROOT, env=env, text=True, capture_output=True)
    (OUT/(mode+'.log')).write_text(result.stdout+result.stderr)
    assert result.returncode == 0, result.stderr
    lines = result.stdout.splitlines()
    assert lines[1:] == expected, result.stdout
    dispatch[mode] = lines[0]
assert dispatch['portable'] == 'accelerated=false'
(OUT/'checks.json').write_text(json.dumps({'passed':True,'cases':len(cases),'unalignedSlices':True,'hashlibAndLegacyParity':True,'dispatch':dispatch},indent=2)+'\n')
print('PASS native build hash identities, boundaries, unaligned slices and portable fallback')
