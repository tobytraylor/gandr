#!/usr/bin/env python3
"""Qualify typed resources through the public Gandr CLI and selected SSG export."""
from pathlib import Path
import json, os, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/resource-contract-cli"
OUT.mkdir(parents=True, exist_ok=True)
work = Path(tempfile.mkdtemp(prefix="gandr resource cli "))
project = work / "project"
env = os.environ | {"GANDR_TEST_RESULTS_DIR": str(ROOT / "build"), "GANDR_REPO_ROOT": str(ROOT), "GANDR_COMPILER_MODE": "process"}

def run(label, *args):
    result = subprocess.run([str(ROOT / "scripts/gandr"), *map(str, args)], cwd=ROOT,
                            env=env, text=True, capture_output=True)
    (OUT / (label + ".log")).write_text(result.stdout + result.stderr)
    if result.returncode:
        raise AssertionError((label, result.returncode, result.stdout, result.stderr))
    return result

run("new", "new", project, "--template", "filesystem-site")
(marker_path := project / "adapter-invoked")
helper_path = project / "routes/helper/helper.goose"
helper_path.parent.mkdir()
helper_path.write_text("""namespace helper;
fn value() -> i64 { return 42; }
""")
(project / "routes/http.goose").write_text("""namespace http;
import std;
import os;
import json;
namespace q = http;
import helper from "./helper";
fn response_body() -> i64 { var marker:u8[>..]=[]; marker.append("called"); assert(write_file_atomic(""" + json.dumps(str(marker_path)) + """, marker)); return 91; }
fn read(body: i64) -> i64 { assert(body == 91); return helper::value(); }
fn close(body: i64) -> bool { assert(body == 91); return true; }
""")
(project / "routes/about.gsx").write_text("""import http from \"./http\";
resource ResponseBody {
    issuer http::response_body() -> ResponseBody;
    consume http::read(ResponseBody) -> i64;
    cleanup http::close(ResponseBody) -> bool;
}
fn Page() {
    let body = http::response_body();
    let alias = body;
    let value = http::read(alias);
    return <main><p>{value}</p></main>;
}
""")
(project / "build.goose").write_text("""import std;
import os;
fn main() {
    var selection: u8[>..] = [];
    selection.append(\"profile=filesystem-site\\nroutes=routes\\nshared=components.gsx\\n\");
    assert(write_file_atomic(\"build/gandr/build-selection\", selection));
}
""")
run("check", "check", project)
run("build", "build", project)
report = json.loads((project / "build/gandr/build-report.json").read_text())
assert report["profile"] == "filesystem-site"
# A normal check/build compiles the adapter but does not execute it.
assert not marker_path.exists()
assert not (project / "build/gandr/static/about/index.html").exists()
# Select the route explicitly, then build/export it as SSG.
(project / "build.goose").write_text((project / "build.goose").read_text().replace(
    "shared=components.gsx\\n", "shared=components.gsx\\nprerender=/about\\n"))
run("prerender", "build", project)
assert marker_path.exists()
run("export", "export", project)
hosting = json.loads((project / "build/gandr/static/hosting.json").read_text())
about = next(route for route in hosting["routes"] if route["path"] == "/about")
assert about["mode"] == "static"
artifact = project / "build/gandr/static/about/index.html"
assert artifact.exists()
before = artifact.read_bytes()
assert b"42" in before
# Only the transitive Goose helper changes. The route and adapter stay intact;
# the normal incremental build must invalidate the native resource closure and
# publish the new value without deleting generated output or caches.
helper_path.write_text("""namespace helper;
fn value() -> i64 { return 84; }
""")
run("helper-update", "build", project)
prerender_artifact = project / "build/gandr/prerender/about/index.html"
assert prerender_artifact.exists()
assert b"84" in prerender_artifact.read_bytes()
run("helper-export", "export", project)
helper_updated = artifact.read_bytes()
assert b"84" in helper_updated and helper_updated != before
# A changed adapter that reports cleanup failure must not replace last-good
# output from the previously successful prerender.
adapter_path = project / "routes/http.goose"
adapter_path.write_text(adapter_path.read_text().replace("return true;", "return false;"))
# Make this request abandon the resource so the cleanup failure is exercised;
# this is separate from the transitive helper invalidation above.
route_path = project / "routes/about.gsx"
route_path.write_text(route_path.read_text().replace("    let value = http::read(alias);\n", "").replace("<p>{value}</p>", "<p>abandoned</p>"))
# Do not delete generated pages, native output or caches: this is the normal
# adapter-only incremental update path.
failed = subprocess.run([str(ROOT / "scripts/gandr"), "build", project], cwd=ROOT, env=env,
                        text=True, capture_output=True)
ssg_failure_retains_last_good = failed.returncode != 0 and artifact.read_bytes() == helper_updated
assert failed.returncode != 0
assert artifact.read_bytes() == helper_updated
(OUT / "report.json").write_text(json.dumps({
    "cliCheck": True, "cliBuild": True, "adapterSkippedDuringBuild": True,
    "selectedPrerender": "/about", "helperOnlyUpdatePublished": True,
    "ssgFailureRetainsLastGood": ssg_failure_retains_last_good,
    "resourceServerOnly": True, "fullSuiteRun": False,
}, indent=2) + "\n")
print("CLI check/build and selected resource prerender passed")
