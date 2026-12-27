#!/usr/bin/env python3
"""Exercise real pending-page generation, link rebasing and safe repeated publication."""
from pathlib import Path
import hashlib
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def article(identifier, body):
    return f'---\ntitle: "{identifier} proposal"\ndescription: "Readable fixture."\neyebrow: "ROADMAP PROPOSAL"\n---\n\n# {identifier} proposal\n\n{body}\n'


with tempfile.TemporaryDirectory(prefix="roadmap-pages-", dir=ROOT / "build") as raw:
    base = Path(raw)
    docs = base / "docs"
    docs.mkdir()
    out = base / "out"
    backlog = base / "burndown.md"
    pending = "# Fixture\n\n## Core\n- [ ] **B002 — Flush** Publish staged values.\n- [x] **B003 — Done** Complete.\n"
    backlog.write_text(pending)
    body = '''See [task API](../design/task-api.md), [text](../reference/text.md#strings),
[auth](../extensions/auth/index.md), [links](../contributing/api-links.md),
[builds](../learn/building/development.md#configuring-builds), and [roadmap](../design/burndown.md).

An inline example: `[inline](../design/burndown.md)`.

````md
[keep](../design/task-api.md)
```
[also keep](../../outside.md)
````

~~~text
[keep too](../../outside.md)
~~~'''
    original = article("B002", body)
    (docs / "B002.md").write_text(original)
    (docs / "B003.md").write_text("Completed history has no publishing requirements.")

    def generate(ok=True):
        result = subprocess.run([str(ROOT / "scripts/gscapabilities"), "--input", backlog,
                                 "--out", out, "--item-docs", docs],
                                cwd=ROOT, text=True, capture_output=True)
        assert (result.returncode == 0) == ok, result.stdout + result.stderr
        return result

    def snapshot():
        return {p.relative_to(out).as_posix(): (p.read_bytes(), p.stat().st_mtime_ns)
                for p in out.rglob("*") if p.is_file()}

    generate()
    page = out / "roadmap-pages/B002.md"
    generated = page.read_text()
    assert 'status: \"queued\"' in generated and 'milestone: \"0.1 Core Language\"' in generated
    assert "](/roadmap/design/task-api.md)" in generated
    assert "](/reference/text#strings)" in generated
    assert "](/extensions/auth)" in generated and "](/learn/contributing/api-links)" in generated
    assert "](/learn/building/development#configuring-builds)" in generated
    assert "](/roadmap)" in generated
    for preserved in ["`[inline](../design/burndown.md)`", body[body.index("````md"):]]:
        assert preserved in generated, "Example bytes changed during link rebasing"
    manifest = json.loads((out / "manifest.json").read_text())
    assert [x["id"] for x in manifest["roadmapPages"]] == ["B002"]
    assert manifest["roadmapPages"][0]["sourceSha256"] == hashlib.sha256(original.encode()).hexdigest()
    assets = manifest["roadmapAssets"]
    assert len(assets) == 1 and assets[0]["url"] == "/roadmap/design/task-api.md"
    assert assets[0]["sha256"] == hashlib.sha256((ROOT / assets[0]["source"]).read_bytes()).hexdigest()
    assert not (out / "roadmap-pages/B003.md").exists()
    # Route discovery alone does not type-check metadata. Compile the actual
    # production layout, with small ordinary navigation components as includes.
    shared = base / "navigation.gsx"
    shared.write_text("fn SiteNav() { return <nav />; }\nfn SiteFooter() { return <footer />; }\n")
    compiled = subprocess.run([str(ROOT / "scripts/gsxc"), page,
                               "--layout", ROOT / "website/layouts/roadmap.gsx",
                               "--include", shared, "--namespace", "roadmap_fixture",
                               "--out", base / "compiled"], cwd=ROOT, text=True, capture_output=True)
    assert compiled.returncode == 0, compiled.stdout + compiled.stderr
    before = snapshot()
    generate()
    assert snapshot() == before, "Unchanged generation rewrote or removed output"
    plan = base / "plan"
    routed = subprocess.run([str(ROOT / "scripts/gsroutes"), "website/routes", plan, base / "public",
                             "--mount", out / "roadmap-pages", "/roadmap", ROOT / "website/layouts/roadmap.gsx"],
                            cwd=ROOT, text=True, capture_output=True)
    assert routed.returncode == 0, routed.stderr
    paths = {item["path"] for item in json.loads((plan / "plan.json").read_text())["routes"]}
    assert "/roadmap/B002" in paths and "/roadmap/details" not in paths
    stale = out / "roadmap-pages/B999.md"
    stale.write_text("stale")
    outside = out / "escape.md"
    outside.write_text("keep")
    (out / "roadmap-pages/.manifest.json").write_text(json.dumps({"files": ["B002.md", "B999.md", "../escape.md"]}))
    generate()
    assert page.exists() and not stale.exists() and outside.read_text() == "keep"
    before = snapshot()
    (docs / "B002.md").write_text(article("B002", "Changed first item before a missing later document."))
    backlog.write_text(pending + "- [ ] **B004 — Missing** A later item.\n")
    assert "missing roadmap item document" in generate(False).stderr
    assert snapshot() == before, "Later validation failure partially published an earlier page"
    backlog.write_text(pending)
    for bad in [article("B002", "[Escape](../../outside.md)"), article("B002", "[Escape](../learn/../../outside.md)"), article("B002", "```goose\nunfinished")]:
        (docs / "B002.md").write_text(bad)
        generate(False)
        assert snapshot() == before
    (docs / "B002.md").write_text(original)
    generate()
    assert snapshot() == before
    backlog.write_text(pending.replace("[ ] **B002", "[x] **B002"))
    generate()
    assert not page.exists(), "A completed item retained its generated page"
    assert json.loads((out / "manifest.json").read_text())["roadmapPages"] == []
print("PASS roadmap articles: checked provenance, exact examples, valid links, unchanged output, safe pruning and failed-publication retention")
