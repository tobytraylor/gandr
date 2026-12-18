#!/usr/bin/env python3
"""B001 profile-builder helper checks; plan semantics stay in Goose."""
from pathlib import Path
import importlib.util, os, shutil, subprocess, sys, tempfile, shlex

ROOT=Path(__file__).resolve().parents[1]
FIXTURE=ROOT/"tests/source_input_profiles.py"
OUT=ROOT/"build/example_profile_build"

def fixture(root):
    spec=importlib.util.spec_from_file_location("source_profiles",FIXTURE); mod=importlib.util.module_from_spec(spec); spec.loader.exec_module(mod); mod.fixture(root)
    # The copied launcher must preserve its cwd while executing the current
    # native publisher binary, so plan paths and hashes resolve under root.
    launcher=root/"scripts/gsexamples"; launcher.write_text(f"#!/usr/bin/env bash\nset -euo pipefail\nexec {shlex.quote(str(ROOT/'build/gsexamples'))} \"$@\"\n"); launcher.chmod(0o755)

def load_helper(root):
    spec=importlib.util.spec_from_file_location("example_profile",root/"scripts/example_profile.py"); module=importlib.util.module_from_spec(spec); spec.loader.exec_module(module); return module
def assert_fail(fn, expected):
    try: fn()
    except Exception as exc:
        assert expected in str(exc), (expected, exc)
        return
    raise AssertionError("expected profile helper failure")
def main():
    if OUT.exists(): shutil.rmtree(OUT)
    OUT.mkdir(parents=True)
    with tempfile.TemporaryDirectory(prefix="gandr-profile-builder-",dir=OUT) as name:
        root=Path(name); fixture(root); helper=load_helper(root); raw,plan=helper.capture(root,"bool-callbacks"); helper.finish(root,"bool-callbacks",raw,plan)
        marker=root/plan["out"]/"source-inputs.json"; assert marker.read_bytes()==raw; before=marker.stat().st_mtime_ns; helper.finish(root,"bool-callbacks",raw,plan); assert marker.stat().st_mtime_ns==before and marker.read_bytes()==raw
        source=root/plan["entry"]; original=source.read_bytes(); source.write_bytes(original+b"\n// mutation\n"); assert_fail(lambda: helper.finish(root,"bool-callbacks",raw,plan),"changed during the build"); assert marker.read_bytes()==raw and marker.stat().st_mtime_ns==before
        source.write_bytes(original); raw,plan=helper.capture(root,"bool-callbacks"); helper.finish(root,"bool-callbacks",raw,plan); before=marker.read_bytes(); required=root/"tests/bool_callbacks.mjs"; required.unlink(); assert_fail(lambda: helper.finish(root,"bool-callbacks",raw,plan),"returned non-zero exit status"); assert marker.read_bytes()==before
        shutil.copy2(ROOT/"tests/bool_callbacks.mjs",required)
        shutil.rmtree(root/plan["out"]); (root/plan["out"]).symlink_to(root/"build/other-output",target_is_directory=True); assert_fail(lambda: helper.finish(root,"bool-callbacks",raw,plan),"symlinks"); (root/plan["out"]).unlink(); (root/plan["out"]).mkdir(parents=True); marker=root/plan["out"]/"source-inputs.json"; marker.symlink_to(root/"marker-target"); (root/"marker-target").write_bytes(before); assert_fail(lambda: helper.finish(root,"bool-callbacks",raw,plan),"symlink")
    print("PASS B001 example profile builder helper checks")
if __name__=="__main__": main()
