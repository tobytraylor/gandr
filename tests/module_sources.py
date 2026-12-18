#!/usr/bin/env python3
"""Route Source views include validated compiler module dependencies."""
from pathlib import Path
import json
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
for package_root in ("examples", "extensions"):
    with tempfile.TemporaryDirectory(prefix="gandr-module-sources-", dir=ROOT / "build") as raw:
        project = Path(raw)
        routes = project / "routes"; routes.mkdir()
        package = project / package_root / "lib"; package.mkdir(parents=True)
        helper = package / "card.gsx"
        helper.write_text("fn Card() { return (<strong>imported helper</strong>); }\n")
        (routes / "index.gsx").write_text(
            "fn Page() { return (<main><Shared /></main>); }\n"
        )
        shared = project / "components.gsx"
        shared.write_text(f"import .{package_root}.lib.card;\nfn Shared() {{ return (<span><Card /></span>); }}\n")
        out = project / "generated"; public = project / "public"
        command = ["python3", "scripts/build-site.py", "--routes", str(routes),
                   "--shared", str(shared), "--out", str(out), "--public", str(public)]
        environment = {**__import__("os").environ, "GANDR_SOURCE_ROOT": str(project)}
        result = subprocess.run(command, cwd=ROOT, env=environment, capture_output=True, text=True)
        assert result.returncode == 0, result.stdout + result.stderr
        plan = json.loads((out / "plan.json").read_text())
        route = plan["routes"][0]
        published = json.loads((out / "manifest.json").read_text())
        published_route = published["routes"][0]
        source_entries = published_route.get("sources", [])
        source_paths = [entry["path"] for entry in source_entries]
        assert len(source_paths) == len(set(source_paths)), source_paths
        assert source_paths.count(route["file"]) == 1, source_paths
        harness = out / "source_harness.goose"
        harness.write_text(f'''import std;
    import routes;
    fn main() {{
        let id=page_routes::find("/"); print(page_routes::source_count(id));
        for index in page_routes::source_count(id) {{ print(page_routes::source_file(id,index)); print(page_routes::source_bytes(id,index)); }}
    }}
    ''')
        executable = out / "source_harness"
        built = subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o",
                                str(executable), str(harness)], cwd=ROOT,
                               capture_output=True, text=True)
        assert built.returncode == 0, built.stdout + built.stderr
        output = subprocess.run([str(executable)], check=True, capture_output=True,
                                text=True).stdout
        assert package_root + "/lib/card.gsx" in output, output
        assert "imported helper" in output, output
        assert "components.gsx" not in output, output
        manifest = json.loads((out / route["module"] / "manifest.json").read_text())
        dependency = next(item for item in manifest["dependencies"] if item["path"].endswith(package_root + "/lib/card.gsx"))
        assert dependency["sha256"] == __import__("hashlib").sha256(helper.read_bytes()).hexdigest()
        print("PASS route Source includes validated imported module bytes and excludes unrelated files")
