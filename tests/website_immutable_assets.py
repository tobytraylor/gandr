from pathlib import Path
import json
import sys
import tempfile

workspace=Path(__file__).parents[1]
sys.path.insert(0,str(workspace/'website'))
import buildtools.source_project as module
assert Path(module.__file__).resolve()==(workspace/'website/buildtools/source_project.py').resolve()

with tempfile.TemporaryDirectory() as td:
    root=Path(td); module.ROOT=root
    source=root/'build/sdk-downloads'; output=root/'export/build/sdk-downloads'
    source.mkdir(parents=True); output.mkdir(parents=True)
    asset=source/'archive.bin'; payload=b'unchanged SDK bytes\0'; asset.write_bytes(payload)
    manifest=source/'manifest.json'; manifest.write_text(json.dumps({'assets':{'archive':{
        'file':'build/sdk-downloads/archive.bin','sha256':module.digest(payload)}}}))
    files={'build/sdk-downloads/archive.bin':asset,'build/sdk-downloads/manifest.json':manifest}
    expected=module._immutable_manifest(files)['build/sdk-downloads/archive.bin']
    fence=[]
    def on_change():
        assert not (output/'archive.bin').exists()
        fence.append('pending-before-replacement')
    sha,changed,record=module._reuse_immutable('build/sdk-downloads/archive.bin',asset,output/'archive.bin',{},expected,on_change,output)
    assert changed and fence==['pending-before-replacement'] and sha==module.digest(payload)
    old={'build/sdk-downloads/archive.bin':record}

    reads=0; original=Path.read_bytes
    def counted(path):
        nonlocal_reads[0]+=int(path==asset)
        return original(path)
    nonlocal_reads=[0];Path.read_bytes=counted
    try:
        sha,changed,_=module._reuse_immutable('build/sdk-downloads/archive.bin',asset,output/'archive.bin',old,expected,output_root=output)
    finally: Path.read_bytes=original
    assert not changed and nonlocal_reads[0]==0 and sha==module.digest(payload)

    # Malformed or incomplete receipts fall back to exact validation.
    receipt=root/'receipt.json'
    receipt.write_text('[]');assert module._immutable_receipt(receipt)=={}
    receipt.write_text('null');assert module._immutable_receipt(receipt)=={}
    sha,changed,_=module._reuse_immutable('build/sdk-downloads/archive.bin',asset,output/'archive.bin',{'build/sdk-downloads/archive.bin':[]},expected,output_root=output)
    assert not changed and sha==module.digest(payload)
    output.joinpath('archive.bin').write_bytes(b'corrupt')
    sha,changed,_=module._reuse_immutable('build/sdk-downloads/archive.bin',asset,output/'archive.bin',old,expected,output_root=output)
    assert changed and output.joinpath('archive.bin').read_bytes()==payload

    # A source mutation after read is rejected before the receipt is returned.
    def mutating(path):
        data=original(path)
        if path==asset: asset.write_bytes(b'changed-after-read')
        return data
    Path.read_bytes=mutating
    try:
        try: module._reuse_immutable('build/sdk-downloads/archive.bin',asset,output/'archive.bin',old,expected,output_root=output)
        except ValueError as error: assert 'changed' in str(error)
        else: raise AssertionError('source mutation was accepted')
    finally: Path.read_bytes=original

    # Manifest traversal and symlinked source segments are rejected.
    bad={'assets':{'escape':{'file':'build/sdk-downloads/../escape','sha256':'0'*64}}}
    manifest.write_text(json.dumps(bad))
    try: module._immutable_manifest(files)
    except ValueError as error: assert 'unsafe' in str(error)
    else: raise AssertionError('manifest traversal was accepted')
    manifest.write_text(json.dumps({'assets':{'archive':{'file':'build/sdk-downloads/archive.bin','sha256':expected}}}))
    link=source/'link';link.symlink_to(source)
    try: module._reuse_immutable('build/sdk-downloads/link/archive.bin',link/'archive.bin',output/'link/archive.bin',{},expected,output_root=output)
    except ValueError as error: assert 'symlink' in str(error)
    else: raise AssertionError('symlink segment was accepted')

print('PASS exact immutable asset candidate: fence, receipt, corruption, mutation, traversal and symlink checks')
