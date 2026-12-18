#!/usr/bin/env python3
"""Focused cache contract test with a real route-shaped request and fake planner."""
from pathlib import Path
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HELPER = ROOT / "website/buildtools/include_cache.py"


def run(root, planner, catalog, request, output, cache):
    return subprocess.check_output(["python3", str(HELPER), "--root", str(root), "--planner", str(planner),
                                    "--catalog", str(catalog), "--request", str(request),
                                    "--output", str(output), "--cache", str(cache)], text=True)


with tempfile.TemporaryDirectory() as temporary:
    root = Path(temporary)
    (root / "website").mkdir()
    (root / "website/page.gsx").write_text("fn Page() {}\n")
    (root / "website/shared.gsx").write_text("fn Shared() {}\n")
    (root / "examples").mkdir()
    (root / "examples/card.gsx").write_text("fn Card() {}\n")
    (root / "examples/helper.gsx").write_text("fn Helper() {}\n")
    catalog = root / "modules.json"
    import hashlib
    source_hash = hashlib.sha256((root / "examples/card.gsx").read_bytes()).hexdigest()
    aggregate = root / "aggregate.gsx"
    aggregate.write_bytes((root / "examples/card.gsx").read_bytes())
    aggregate_hash = hashlib.sha256(aggregate.read_bytes()).hexdigest()
    catalog.write_text(json.dumps({"version": 1, "aggregate": "aggregate.gsx",
                                   "aggregateSha256": aggregate_hash,
                                   "modules": [{"file": "examples/card.gsx", "sha256": source_hash}]}))
    planner = root / "planner.py"
    planner.write_text("""#!/usr/bin/env python3
import json,sys
from pathlib import Path
count = Path('planner-count')
count.write_text(str(int(count.read_text() or '0') + 1) if count.exists() else '1')
v=json.loads(open(sys.argv[2]).read()); r=v['routes'][0]
routes=[]
for r in v['routes']:
 routes.append({'path':r['path'],'includes':['examples/card.gsx'] if 'card' in open(r['file']).read() else []})
open(sys.argv[3],'w').write(json.dumps({'version':1,'routes':routes,'inputs':[{'file':'aggregate.gsx','sha256':__import__('hashlib').sha256(open('aggregate.gsx','rb').read()).hexdigest()},{'file':'examples/helper.gsx','sha256':__import__('hashlib').sha256(open('examples/helper.gsx','rb').read()).hexdigest()}]}))
""")
    planner.chmod(0o755)
    request = root / "request.json"
    route = {"path": "/page", "file": "website/page.gsx", "layouts": [], "includes": ["website/shared.gsx"]}
    request.write_text(json.dumps({"shared": ["website/shared.gsx"], "routes": [route]}))
    output, cache = root / "out.json", root / "cache.json"
    first = json.loads(run(root, planner, catalog, request, output, cache))
    assert first == {"built": 1, "reused": 0, "routes": 1}, first
    assert (root / "planner-count").read_text() == "1"
    second = json.loads(run(root, planner, catalog, request, output, cache))
    assert second == {"built": 0, "reused": 1, "routes": 1}, second
    assert (root / "planner-count").read_text() == "1"
    (root / "website/page.gsx").write_text("fn Page() { Card(); }\n")
    third = json.loads(run(root, planner, catalog, request, output, cache))
    assert third == {"built": 1, "reused": 0, "routes": 1}, third
    assert (root / "planner-count").read_text() == "2"
    (root / "website/other.gsx").write_text("fn Page() {}\n")
    other = dict(route, path="/other", file="website/other.gsx")
    request.write_text(json.dumps({"shared": ["website/shared.gsx"], "routes": [route, other]}))
    fourth = json.loads(run(root, planner, catalog, request, output, cache))
    assert fourth == {"built": 1, "reused": 1, "routes": 2}, fourth
    assert (root / "planner-count").read_text() == "3"
    (root / "website/shared.gsx").write_text("fn Shared() { Changed(); }\n")
    fifth = json.loads(run(root, planner, catalog, request, output, cache))
    assert fifth == {"built": 2, "reused": 0, "routes": 2}, fifth
    assert (root / "planner-count").read_text() == "4"
    (root / "examples/helper.gsx").write_text("fn Helper() { Changed(); }\n")
    sixth = json.loads(run(root, planner, catalog, request, output, cache))
    assert sixth == {"built": 2, "reused": 0, "routes": 2}, sixth
    assert (root / "planner-count").read_text() == "5"
print("PASS include dependency cache: batch, hit, route and transitive invalidation")
