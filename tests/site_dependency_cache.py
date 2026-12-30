#!/usr/bin/env python3
"""Exercise the actual site-build dependency helpers, not a second cache model."""
from pathlib import Path
import json, os, subprocess, tempfile
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'build/site-dependency-cache';OUT.mkdir(parents=True,exist_ok=True)
source=(ROOT/'tools/site_build.goose').read_text()
assert source.count('fn main() {')==1
source=source.replace('fn main() {','fn original_site_build_entry() {',1)+'''
fn main() {
    let argv=args(); assert(argv.len==4);
    let mode=argv[1]; let file=argv[2]; let directory=argv[3];
    if mode=="tool" {
        check_mode=true; capture_tools();
        assert(write_file_atomic(file,"changed compiler bytes\\n"));
        verify_tools();
    } else if mode=="tree" {
        dependency_tree_fingerprint(directory);
        assert(write_file_atomic(str(directory,"/added.goose"),"// added member\\n"));
        verify_dependency_trees();
    } else {
        let first=dependency_digest(file); let second=dependency_digest(file);
        assert(gs::same(first,second) && dependency_digests.len==1);
        if mode=="file" { assert(write_file_atomic(file,"changed\\n")); }
        verify_dependency_digests();
    }
    print("PASS production dependency helpers");
}
'''
# Match tools/' relative imports without copying compiler/runtime source.
probe=ROOT/'build/site_dependency_probe.goose';probe.write_text(source)
binary=OUT/'probe'
result=subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(binary),str(probe)],cwd=ROOT,text=True,capture_output=True)
(OUT/'compile.log').write_text(result.stdout+result.stderr)
assert result.returncode==0,result.stderr
with tempfile.TemporaryDirectory(dir=OUT) as tmp:
    base=Path(tmp);package=base/'package';package.mkdir();(package/'existing.goose').write_text('// member\n')
    file=base/'shared.gsx'
    for mode,message in [('ok','PASS production dependency helpers'),('file','shared dependency changed during build'),('tree','shared dependency package changed during build'),('tool','GSX compiler changed during build')]:
        file.write_text('original\n')
        result=subprocess.run([str(binary),mode,str(file),str(package)],cwd=ROOT,env=os.environ|{'GANDR_GSXC':str(file)},text=True,capture_output=True)
        (OUT/(mode+'.log')).write_text(result.stdout+result.stderr)
        assert (result.returncode==0)==(mode=='ok'),result.stderr
        assert message in result.stdout+result.stderr,result.stderr
(OUT/'checks.json').write_text(json.dumps({'passed':True,'productionHelpers':True,'unchangedMemo':True,'fileMutationRejected':True,'packageAdditionRejected':True,'compilerMutationRejected':True})+'\n')
print('PASS production dependency memo and fresh file/package validation')
