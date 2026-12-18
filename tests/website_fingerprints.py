#!/usr/bin/env python3
"""Real file/tool replacement checks for website hash reuse and publication guards."""
from pathlib import Path
import concurrent.futures,hashlib,importlib.util,json,os,tempfile
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('website_fingerprints',ROOT/'website/buildtools/fingerprints.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
checks=[]
OUT=ROOT/'build/website-hashing';OUT.mkdir(parents=True,exist_ok=True)
with tempfile.TemporaryDirectory(dir=OUT,prefix='fingerprints-') as raw:
    folder=Path(raw);source=folder/'source';source.write_bytes(b'one')
    cache=module.FileDigests();expected=hashlib.sha256(b'one').hexdigest()
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
        values=list(pool.map(lambda _:cache.digest(source),range(32)))
    assert values==[expected]*32 and cache.report()['contentReads']==1
    checks.append('parallel checks read stable content once')
    previous=source.stat();source.write_bytes(b'two');os.utime(source,ns=(previous.st_atime_ns,previous.st_mtime_ns))
    try:cache.verify([(source,expected)],fresh=True)
    except ValueError:pass
    else:raise AssertionError('backdated source accepted')
    assert cache.digest(source)==hashlib.sha256(b'two').hexdigest();checks.append('fresh guard detects same-size backdated edits')
    previous=source.stat();replacement=folder/'replacement';replacement.write_bytes(b'new');os.utime(replacement,ns=(previous.st_atime_ns,previous.st_mtime_ns));replacement.replace(source)
    assert cache.digest(source)==hashlib.sha256(b'new').hexdigest();checks.append('atomic replacement invalidates')
    expected=cache.digest(source);reads=cache.report()['contentReads']
    cache.verify([(source,expected),(source.parent/'.'/source.name,expected)],fresh=True)
    assert cache.report()['contentReads']==reads+1;checks.append('fresh guard deduplicates aliases and reads bytes again')
    source.write_bytes(b'bad')
    try:cache.verify([(source,expected)],fresh=True)
    except ValueError:pass
    else:raise AssertionError('stale source accepted')
    checks.append('source change before publication rejected')
    source.unlink()
    try:cache.verify([(source,expected)],fresh=True)
    except ValueError:pass
    else:raise AssertionError('deleted source accepted')
    checks.append('deleted input rejected')
    tool=folder/'tool';(tool/'bin').mkdir(parents=True);(tool/'stdlib-web').mkdir()
    binary=tool/'bin/goosew';binary.write_bytes(b'wasm-tool');library=tool/'stdlib-web/base.goose';library.write_bytes(b'library')
    sdk=module.WasmSDK();first,state=sdk.fingerprint(tool);assert sdk.fingerprint(tool)==(first,state)
    assert sdk.report()=={'computed':1,'reused':1};checks.append('watch session reuses SDK fingerprint')
    actual=hashlib.sha256()
    for p in [binary,library]:actual.update(str(p.relative_to(tool)).encode());actual.update(p.read_bytes())
    assert first==actual.hexdigest();checks.append('SDK key remains compatible with prior content hashing')
    previous=binary.stat();binary.write_bytes(b'neww-tool');os.utime(binary,ns=(previous.st_atime_ns,previous.st_mtime_ns))
    changed,new_state=sdk.fingerprint(tool,fresh=True);assert changed!=first;checks.append('backdated SDK replacement invalidates session')
    extra=tool/'stdlib-web/extra.goose';extra.write_bytes(b'extra');added,added_state=sdk.fingerprint(tool);assert added!=changed
    assert module.wasm_state(tool)[1]==added_state;extra.unlink();assert module.wasm_state(tool)[1]!=added_state
    checks.append('SDK added and removed files change publication identity')
(OUT/'fingerprint-proof.json').write_text(json.dumps({'checks':checks,'fullSuiteRun':False},indent=2)+'\n')
print('PASS website fingerprints:',len(checks),'source/tool/cache checks')
