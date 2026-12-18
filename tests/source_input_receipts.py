#!/usr/bin/env python3
"""Receipt-v2 contract checks in isolated copied source fixtures."""
from pathlib import Path
import copy, hashlib, json, shutil, subprocess, tempfile, os, sys
ROOT=Path(__file__).resolve().parents[1]; SANITIZE="--sanitize" in sys.argv; OUT=ROOT/("build/source_input_receipts_san" if SANITIZE else "build/source_input_receipts"); VERIFIER=ROOT/"scripts/gexample-verify"
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def run(cmd,cwd,ok=True):
    r=subprocess.run([str(x) for x in cmd],cwd=cwd,capture_output=True,text=True,env={**os.environ,"ASAN_OPTIONS":"detect_leaks=0:halt_on_error=1","UBSAN_OPTIONS":"halt_on_error=1:print_stacktrace=1"})
    if ok: assert r.returncode==0,(r.stdout,r.stderr)
    else: assert r.returncode!=0
    return r
def fixture(root):
    for d in ("packages/compiler","packages/formatting","packages/runtime/tasks","packages/browser"): shutil.copytree(ROOT/d,root/d)
    for rel in ("examples/reactivity/examples/BoolCallbacks.gsx","scripts/build-solid.py","tests/bool_callbacks.mjs","tests/bool_callbacks.py","examples/async/Refresh.gsx","examples/async/RefreshFunctions.gsx","examples/async/RefreshDependent.gsx","examples/async/signal-capabilities.goose","examples/async/signal-server.goose","scripts/build-refresh-async.py","tests/refresh_async.mjs","tests/async_signals.py","scripts/example_profile.py","tools/examples.goose","scripts/gsexamples","scripts/compiler_bootstrap.py","scripts/gsxc","scripts/goose","tests/profile_evidence.mjs"):
        t=root/rel;t.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/rel,t)
def verify(receipt,cwd,diagnostic):
    p=cwd/"receipt.json";p.write_text(json.dumps(receipt,separators=(",",":"))+"\n");r=run([VERIFIER,p],cwd,ok=not diagnostic)
    if diagnostic: assert diagnostic in r.stderr,(diagnostic,r.stderr)
def main():
    global VERIFIER
    OUT.mkdir(parents=True,exist_ok=True);cases=[]
    extra=[]
    if SANITIZE:
        wrapper=OUT/'gccsanwrapper'
        wrapper.write_text('#!/usr/bin/env bash\nset -euo pipefail\nexec gcc -fsanitize=address,undefined -fno-omit-frame-pointer "$@"\n'); wrapper.chmod(0o755)
        extra=['--standalone','--cc',wrapper]
        VERIFIER=OUT/'gexample-verify-san'
        run([ROOT/'scripts/goose','build','--debug',*extra,'-o',VERIFIER,ROOT/'tools/example_verify.goose'],ROOT)
    with tempfile.TemporaryDirectory(prefix="gandr-receipt-v2-",dir=OUT) as name:
        root=Path(name);fixture(root)
        # Build the canonical Goose publisher once, then execute it in the
        # isolated root so profile_plan::emit('.') hashes the copied files.
        publisher=OUT/"gsexamples";run([ROOT/"scripts/goose","build","--debug",*extra,"-o",publisher,ROOT/"tools/examples.goose"],ROOT)
        receipts={}
        for profile in ("bool-callbacks","async-refresh"):
            plan=root/f"{profile}-plan.json";r=run([publisher,"--verification-plan",profile],root);plan.write_text(r.stdout);data=json.loads(r.stdout);source=root/data["entry"]
            required=[root/data["out"] / "manifest.json",root/data["out"] / f"{data['namespace']}.goose",root/data["out"] / "client.goose",root/data["publicWasm"]]
            for a in required:a.parent.mkdir(parents=True,exist_ok=True);a.write_bytes(b"fixture artifact\n")
            source_item={"path":data["entry"],"sha256":sha(source)};tests=[{"id":t,"status":"passed","target":data["id"],"profile":data["profile"],"sourceSha256":source_item["sha256"]} for t in data["requiredTests"]]
            entry={"id":data["id"],"profile":data["profile"],"source":source_item,"sourcePlan":{"path":plan.name,"sha256":sha(plan)},"requiredTests":tests,"tests":tests,"artifacts":[{"path":str(a.relative_to(root)),"sha256":sha(a)} for a in required]}
            if profile=="bool-callbacks":
                for key in ("host","harness"):
                    q=root/f"{key}.js";q.write_bytes(b"host fixture\n");entry[key]={"path":q.name,"sha256":sha(q)}
            receipts[profile]={"version":2,"examples":[entry]};verify(receipts[profile],root,None);cases.append(profile+"-valid")
        # Config, plan, source, test and artifact mutations must each produce
        # a useful diagnostic, not merely a nonzero exit.
        for profile,base in receipts.items():
            for label,mutate,diag in (("missing-source-plan",lambda e:e.pop("sourcePlan"),"sourcePlan"),("forged-plan-hash",lambda e:e["sourcePlan"].update(sha256="0"*64),"source plan hash"),("missing-test",lambda e:e["requiredTests"].pop(),"omitted required test"),("missing-artifact",lambda e:e["artifacts"].pop(),"missing required artifact"),("extra-artifact",lambda e:e["artifacts"].append(copy.deepcopy(e["artifacts"][0])),"duplicate v2 artifact"),("unknown-profile",lambda e:e.update(id="unknown"),"unknown v2 profile")):
                bad=copy.deepcopy(base);mutate(bad["examples"][0]);verify(bad,root,diag);cases.append(profile+"-"+label)
        for key in ('host','harness'):
            bad=copy.deepcopy(receipts['bool-callbacks']); bad['examples'][0].pop(key)
            verify(bad,root,'requires host and harness'); cases.append('missing-'+key)
            bad=copy.deepcopy(receipts['bool-callbacks']); bad['examples'][0][key]['sha256']='0'*64
            verify(bad,root,key+' changed'); cases.append('corrupt-'+key)
        extra=root/'build/extra-fixture'; extra.parent.mkdir(parents=True,exist_ok=True); extra.write_bytes(b'additional checked artifact')
        bad=copy.deepcopy(receipts['async-refresh']); bad['examples'][0]['artifacts'].append({'path':'build/extra-fixture','sha256':sha(extra)})
        verify(bad,root,None); cases.append('valid-extra-artifact')
        extra.write_bytes(b'changed extra artifact')
        verify(bad,root,'artifact changed'); cases.append('corrupt-extra-artifact')
        helper=root/"packages/compiler/common.goose";helper.write_bytes(helper.read_bytes()+b"\n// changed helper\n")
        bad=copy.deepcopy(receipts["async-refresh"]);bad["examples"][0]["artifacts"][0]["sha256"]=sha(root/data["out"] / "manifest.json");verify(bad,root,"stale input hash");cases.append("changed-helper-artifact-only")
        source=root/data["entry"];source.write_bytes(source.read_bytes()+b"\n// corrupt source\n");bad=copy.deepcopy(receipts["async-refresh"]);verify(bad,root,"source changed");cases.append("corrupt-source")
    (OUT/"checks.json").write_text(json.dumps({"format":1,"status":"passed","cases":cases,"testSha256":sha(Path(__file__)),"sanitizers":SANITIZE},indent=2)+"\n");print("PASS source receipt v2 checks")
if __name__=="__main__":main()
