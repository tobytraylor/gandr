"""Process-level checks for compiler-backed tool wrappers."""
from pathlib import Path
import json, os, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
NAMES = ["gsxc", "gandr", "gbind", "gexample-verify", "gscapabilities", "gsdoc", "gsexamples", "gsroutes", "gsxfmt"]

FAKE = """#!/usr/bin/env python3
import os,pathlib,sys
if sys.argv[1:2] == ['--parse-cli']:
 sys.stdout.buffer.write(b'\\0'.join(a.encode() for a in sys.argv[2:])+b'\\0'); raise SystemExit(0)
if sys.argv[1:2] == ['toolchain']:
 print(__import__('json').dumps({'cc':{'name':'gcc','style':'cc','path':str(pathlib.Path(__file__).resolve().parent/'fake-cc')}}));raise SystemExit(0)
if sys.argv[1:2] == ['build']:
 assert sys.argv[sys.argv.index('--stdlib')+1] == str(pathlib.Path(__file__).resolve().parents[1]/'.tools/goose-v2026.6-linux-x64/stdlib')
 out=pathlib.Path(sys.argv[sys.argv.index('-o')+1]); c=pathlib.Path(os.environ['FAKE_BUILD_COUNT']); c.write_text(str(int(c.read_text())+1)); out.write_text('#!/usr/bin/env python3\\nimport json,os,sys\\nif sys.argv[1:2] == [\\'--parse-cli\\']:\\n sys.stdout.buffer.write(b\\'\\\\0\\'.join(a.encode() for a in sys.argv[2:])+b\\'\\\\0\\'); raise SystemExit(0)\\nprint(json.dumps({\\"argv\\":sys.argv[1:],\\"cwd\\":os.getcwd(),\\"stdin\\":sys.stdin.read(),\\"env\\":os.environ.get(\\"GANDR_PROJECT_ROOT\\")}))\\n'); out.chmod(0o700)
"""

def main():
    base=Path(tempfile.mkdtemp(prefix="gandr-wrapper-check-")); root=base/"framework with spaces"; root.mkdir(); caller=base/"caller with spaces"; caller.mkdir()
    try:
        (root/"scripts").mkdir(); (root/"tools").mkdir(); (root/"packages/compiler").mkdir(parents=True); (root/"packages/formatting").mkdir(parents=True); (root/"packages/highlight").mkdir(parents=True); (root/"packages/runtime/tasks/third_party/goose_text").mkdir(parents=True); (root/"packages/cli/third_party").mkdir(parents=True); (root/"extensions/prompts").mkdir(parents=True); (root/"tools/verification/profile_plan").mkdir(parents=True); (root/"tools/verification/example_evidence").mkdir(parents=True); (root/"website/examples").mkdir(parents=True); (root/"website/documentation").mkdir(parents=True); (root/"website/features").mkdir(parents=True); (root/"website/roadmap").mkdir(parents=True); (root/"bindings/runtime").mkdir(parents=True); (root/"build").mkdir()
        for name in NAMES: shutil.copy2(ROOT/"scripts"/name,root/"scripts"/name); (root/"scripts"/name).chmod(0o755)
        shutil.copy2(ROOT/"scripts/compiler_bootstrap.py",root/"scripts/compiler_bootstrap.py")
        fake=root/"scripts/goose"; fake.write_text(FAKE); fake.chmod(0o755)
        (root/"scripts/fake-cc").write_text("#!/bin/sh\nexit 0\n"); (root/"scripts/fake-cc").chmod(0o755)
        pinned=root/".tools/goose-v2026.6-linux-x64"; (pinned/"stdlib").mkdir(parents=True); shutil.copy2(fake,pinned/"goose"); (pinned/"goose").chmod(0o755); (pinned/"stdlib/os.goose").write_text("stub")
        for n in ("common.goose","sha256.goose","bindings.goose","routes.goose","formatter.goose"): (root/"packages/compiler"/n).write_text(n)
        (root/"packages/highlight/syntax.goose").write_text("syntax")
        (root/"packages/runtime/tasks/third_party/goose_text/text.goose").write_text("text")
        for n in ("formatter.goose","example_evidence.goose"): (root/"packages/formatting"/n).write_text(n)
        for n in ("gandr.goose","example_verify.goose","capabilities.goose","doctest.goose","examples.goose","routes.goose","format.goose","site_build.goose","site_build.build"): (root/"tools"/n).write_text(n)
        for n in ("profile_plan.goose",): (root/"tools/verification/profile_plan"/n).write_text(n)
        for n in ("example_evidence.goose",): (root/"tools/verification/example_evidence"/n).write_text(n)
        for n in ("gandr.goose", "scaffolding.goose", "scaffold_questions.goose", "gandr_exec.c", "gandr.build"): (root/"packages/cli"/n).write_text(n)
        (root/"packages/cli/third_party/goose_argparse").mkdir()
        (root/"website/examples/catalog.goose").write_text("catalog"); (root/"scripts/install-toolchain.sh").write_text("goose-v2026.6-linux-x64 goose-to-wasm-v2026.6-10-linux-x64")
        count=root/"count"; count.write_text("0"); env={**os.environ,"FAKE_BUILD_COUNT":str(count)}
        args={name:["--contract-probe","argument with spaces","Ω"] for name in NAMES}
        args["gsxfmt"].append("-")
        env.pop("GANDR_PROJECT_ROOT",None)
        env["GOOSE_STDLIB"]=str(caller/"unrelated-missing-stdlib")
        def call(name):
            stdin="Ω unsaved source\n" if name=="gsxfmt" else ""
            result=subprocess.run([str(root/"scripts"/name),*args[name]],cwd=caller,env=env,input=stdin,capture_output=True,text=True)
            assert result.returncode==0,(name,result.stderr)
            observed=json.loads(result.stdout)
            expected_args=(["--runtime",str(root/"bindings/runtime")] if name=="gbind" else [])+args[name]
            assert observed["argv"]==expected_args,(name,observed)
            assert observed["cwd"]==str(root if name in {"gsexamples","gscapabilities"} else caller),(name,observed)
            assert observed["stdin"]==stdin,(name,observed)
            assert observed["env"]==(str(root) if name=="gsxc" else None),(name,observed)
        for name in NAMES:
            call(name)
        first=int(count.read_text()); assert first==len(NAMES),first
        mtimes={n:(root/"build"/n).stat().st_mtime_ns for n in NAMES}
        for name in NAMES:
            call(name)
        assert int(count.read_text())==first and all((root/"build"/n).stat().st_mtime_ns==mtimes[n] for n in NAMES)
        source=root/"packages/compiler/common.goose"; old=source.read_text(); source.write_text("X"*len(old)); os.utime(source,ns=(1,1))
        for name in NAMES:
            call(name)
        assert int(count.read_text())==first+len(NAMES)
        optimized=json.loads((root/"build/gsxc.bootstrap.json").read_text())
        assert optimized['buildContext']['profile']=='checked-O2-v1'
        assert '--debug' in optimized['command'] and '--cc' in optimized['command']
        wrapper=root/'build/gsxc.checked-cc'
        assert wrapper.read_text().endswith(' "$@" -O2\n')
        assert optimized['buildContext']['realCompiler']==str(root/'scripts/fake-cc')
        compiler=root/'scripts/fake-cc';compiler.write_text(compiler.read_text()+'# toolchain edit\n')
        call('gsxc');assert int(count.read_text())==first+len(NAMES)+1
        out=ROOT/"build/tool-bootstrap-wrapper-checks.json"; out.write_text(json.dumps({"format":1,"status":"passed","wrappers":NAMES,"firstBuilds":first,"rebuildsAfterSameSizeBackdatedSource":len(NAMES),"verifiedContracts":["exact argv with spaces and Unicode","formatter stdin","per-tool cwd","gbind runtime prefix","gsxc root environment","framework/caller paths with spaces","explicit pinned native stdlib even with unrelated GOOSE_STDLIB","checked C-O2 profile and compiler binary invalidation"]},indent=2)+"\n")
        print("tool bootstrap wrapper checks passed")
    finally: shutil.rmtree(base,ignore_errors=True)

if __name__=="__main__": main()
