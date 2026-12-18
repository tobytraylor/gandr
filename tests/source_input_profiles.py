#!/usr/bin/env python3
"""B001 canonical profile checks; orchestration only, logic remains Goose."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess, tempfile

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"build/source_input_profiles"
FIXTURE_SOURCE=ROOT/"tests/fixtures/source_input_profiles.goose"
TOOL=ROOT/".tools/goose-v2026.5-linux-x64"; STDLIB=TOOL/"stdlib"

def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def run(cmd,ok=True,env=None,stdout=subprocess.PIPE,stderr=subprocess.PIPE):
    p=subprocess.run([str(x) for x in cmd],cwd=ROOT,env=env,capture_output=False,text=True,stdout=stdout,stderr=stderr)
    if ok: assert p.returncode==0,p.stderr
    else: assert p.returncode!=0
    return p
def fixture(root):
    # Keep each negative fixture self-contained under OUT; never mutate the
    # canonical authoring fixture while exercising source-root discovery.
    target=root/"tests/fixtures/source_input_profiles.goose"; target.parent.mkdir(parents=True,exist_ok=True); shutil.copy2(FIXTURE_SOURCE,target)
    paths=set()
    for profile in ("bool-callbacks","async-refresh"):
        plan=json.loads(run([ROOT/"scripts/gsexamples","--verification-plan",profile]).stdout)
        paths.update(item["path"] for item in plan["sourceInputs"])
    for relative in sorted(paths):
        target=root/relative;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(ROOT/relative,target)
def main():
    if OUT.exists(): shutil.rmtree(OUT)
    OUT.mkdir(parents=True); wrapper=OUT/"gccsanwrapper"; wrapper.write_text("#!/usr/bin/env bash\nset -euo pipefail\nexec gcc -fsanitize=address,undefined -fno-omit-frame-pointer \"$@\"\n"); wrapper.chmod(0o755)
    normal=OUT/"source-input-fixture"; san=OUT/"source-input-fixture-san"; base=[ROOT/"scripts/goose","build","--debug","--stdlib",STDLIB]
    run(base+["-o",normal,FIXTURE_SOURCE]); run(base+["--standalone","--cc",wrapper,"-o",san,FIXTURE_SOURCE])
    plans={}
    for profile in ("bool-callbacks","async-refresh","boundary-children","loading-errored","reveal-errored","server-loading","server-errored","server-reveal","dashboard","owned-text","text-inputs","nested-errored","auth-application","auth-reads"):
        plan=OUT/(profile+".json"); run([normal,"--root",ROOT,"--id",profile,"--out",plan,"--alias-check"]); data=json.loads(plan.read_text()); assert data["format"]==1 and data["coverage"]=="declared-source-inputs" and data["id"]==profile and data["sourceInputs"]; run([normal,"--root",ROOT,"--id",profile,"--validate",plan]); plans[profile]=plan
        for field,value in (("format",99),("namespace","wrong"),("requiredTests",[]),("unexpected",True)):
            altered=OUT/(profile+"-"+field+".json"); changed=dict(data); changed[field]=value; altered.write_text(json.dumps(changed,separators=(",",":"))+"\n"); run([normal,"--root",ROOT,"--id",profile,"--validate",altered],ok=False)
        altered=OUT/(profile+"-role.json"); changed=dict(data); changed["sourceInputs"]=[dict(data["sourceInputs"][0],role="wrong-role")]+data["sourceInputs"][1:]; altered.write_text(json.dumps(changed,separators=(",",":"))+"\n"); run([normal,"--root",ROOT,"--id",profile,"--validate",altered],ok=False)
        duplicate=OUT/(profile+"-duplicate-key.json"); duplicate.write_text(plan.read_text().replace('"format":1,','"format":1,"format":1,',1)); run([normal,"--root",ROOT,"--id",profile,"--validate",duplicate],ok=False)
        if profile=="async-refresh":
            altered=OUT/"async-refresh-functions.json"; changed=dict(data); changed["functions"]="examples/async/OtherFunctions.gsx"; altered.write_text(json.dumps(changed,separators=(",",":"))+"\n"); run([normal,"--root",ROOT,"--id",profile,"--validate",altered],ok=False)
    run([normal,"--root",ROOT,"--id","does-not-exist","--out",OUT/"unknown.json"],ok=False)
    for profile in ("bool-callbacks","async-refresh","boundary-children","loading-errored","reveal-errored","server-loading","server-errored","server-reveal","dashboard","owned-text","text-inputs","nested-errored","auth-application","auth-reads"):
        for binary,suffix,opts in ((normal,"normal",{}),(san,"asan-ubsan",{"ASAN_OPTIONS":"detect_leaks=0:halt_on_error=1","UBSAN_OPTIONS":"halt_on_error=1:print_stacktrace=1"})):
            out=OUT/(profile+"-"+suffix+".json"); so=OUT/(profile+"-"+suffix+".stdout"); se=OUT/(profile+"-"+suffix+".stderr")
            with so.open("w") as fo,se.open("w") as fe: run([binary,"--root",ROOT,"--id",profile,"--out",out,"--alias-check"],env={**os.environ,**opts},stdout=fo,stderr=fe)
            assert out.exists() and so.exists() and se.exists(); json.loads(out.read_text())
    with tempfile.TemporaryDirectory(prefix="gandr-source-input-",dir=OUT) as name:
        copied=Path(name); fixture(copied); plan=copied/"plan.json"; run([normal,"--root",copied,"--id","bool-callbacks","--out",plan]); second=copied.parent/(copied.name+"-same"); fixture(second); second_plan=second/"plan.json"; run([normal,"--root",second,"--id","bool-callbacks","--out",second_plan]); assert plan.read_bytes()==second_plan.read_bytes()
        cache=copied/"packages/compiler/__pycache__"; cache.mkdir(); (cache/"unused.cpython-314.pyc").write_bytes(b"generated cache"); (copied/"packages/compiler/unused.pyc").write_bytes(b"generated cache")
        cached=copied/"cached-plan.json"; run([normal,"--root",copied,"--id","bool-callbacks","--out",cached]); assert cached.read_bytes()==plan.read_bytes(),"generated Python caches must not change authored source identity"
        hidden=copied/"packages/compiler/.profile-hidden.goose"; hidden.write_text("// hidden\n"); deep=copied/"packages/routing/deeper"; deep.mkdir(); (deep/"new.goose").write_text("// deep\n"); failed=run([normal,"--root",copied,"--id","bool-callbacks","--validate",plan],ok=False); assert "sourceInputs set is incomplete" in failed.stderr, failed.stderr
        helper_root=copied.parent/(copied.name+"-helper"); fixture(helper_root); helper_plan=helper_root/"plan.json"; run([normal,"--root",helper_root,"--id","bool-callbacks","--out",helper_plan]); helper=helper_root/"packages/compiler/common.goose"; helper.write_bytes(helper.read_bytes()+b"\n// mutation\n"); failed=run([normal,"--root",helper_root,"--id","bool-callbacks","--validate",helper_plan],ok=False); assert "stale input hash" in failed.stderr
        missing_root=copied.parent/(copied.name+"-missing"); fixture(missing_root); missing_plan=missing_root/"plan.json"; run([normal,"--root",missing_root,"--id","bool-callbacks","--out",missing_plan]); (missing_root/"packages/compiler/common.goose").unlink(); failed=run([normal,"--root",missing_root,"--id","bool-callbacks","--validate",missing_plan],ok=False); assert "missing declared input" in failed.stderr or "sourceInputs set" in failed.stderr or "unexpected source input: packages/compiler/common.goose" in failed.stderr, failed.stderr
    publication=[ROOT/"build/site-examples/examples.gsx",ROOT/"build/site-examples/manifest.json"]; before={p:digest(p) for p in publication if p.exists()}
    for profile,expected in plans.items():
        actual=OUT/("registered-"+profile+".json"); f=actual.open("w"); run([ROOT/"scripts/gsexamples","--verification-plan",profile],stdout=f); f.close(); assert actual.read_bytes()==expected.read_bytes()
    assert before=={p:digest(p) for p in publication if p.exists()}; run([ROOT/"scripts/gsexamples","--unknown"],ok=False); run([ROOT/"scripts/gsexamples","--verification-plan","missing-profile"],ok=False)
    artifacts=[FIXTURE_SOURCE,normal,san,wrapper]+sorted(OUT.glob("*.json"))+sorted(OUT.glob("*.stdout"))+sorted(OUT.glob("*.stderr")); report={"format":1,"status":"passed","fixture":{"path":str(FIXTURE_SOURCE.relative_to(ROOT)),"sha256":digest(FIXTURE_SOURCE)},"sourceSha256":digest(FIXTURE_SOURCE),"harnessSha256":digest(FIXTURE_SOURCE),"binaries":{"normal":digest(normal),"asan-ubsan":digest(san)},"logs":[{"path":str(p.relative_to(OUT)),"sha256":digest(p)} for p in sorted(OUT.glob("*.stdout"))+sorted(OUT.glob("*.stderr"))],"artifacts":[{"path":str(p.relative_to(OUT)) if p.is_relative_to(OUT) else str(p.relative_to(ROOT)),"sha256":digest(p)} for p in artifacts]}; (OUT/"checks.json").write_text(json.dumps(report,indent=2)+"\n"); print("PASS canonical B001 source-input fixture")
if __name__=="__main__": main()
