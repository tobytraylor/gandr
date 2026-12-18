#!/usr/bin/env python3
"""Focused proof for the website build's bounded duplicate coordinator."""
from __future__ import annotations

import json
import os
import runpy
import shutil
from unittest.mock import patch
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "website" / "buildtools"))
from session import BuildSession


def run() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-session-", dir=ROOT / "build") as raw:
        root = Path(raw)
        (root / "src").mkdir()
        (root / "src" / "input.txt").write_text("one\n")
        (root / "build" / "stage").mkdir(parents=True)
        (root / "build" / "public").mkdir(parents=True)
        (root / "build" / "gsxc").write_bytes(b"compiler-v1")
        counter = root / "build" / "counter.txt"
        output = root / "build" / "stage" / "artifact.txt"
        public = root / "build" / "public" / "artifact.wasm"
        script = (
            "from pathlib import Path; import sys; "
            "p=Path(sys.argv[1]); q=Path(sys.argv[2]); c=Path(sys.argv[3]); "
            "c.write_text(str(int(c.read_text())+1) if c.exists() else '1'); "
            "p.write_text('output'); q.write_text('wasm')"
        )
        command = [sys.executable, "-c", script, str(output), str(public), str(counter)]
        registry = root / "build" / "session.json"
        old = os.environ.get("GANDR_WEBSITE_BUILD_SESSION")
        os.environ["GANDR_WEBSITE_BUILD_SESSION"] = str(registry)
        try:
            first = BuildSession(root).run("profile", command, ["build/stage", "build/public"], cwd=root)
            second = BuildSession(root).run("profile", command, ["build/stage", "build/public"], cwd=root)
            assert first is False and second is True
            assert counter.read_text() == "1"

            public.unlink()
            third = BuildSession(root).run("profile", command, ["build/stage", "build/public"], cwd=root)
            assert third is False and counter.read_text() == "2"

            (root / "src" / "input.txt").write_text("two\n")
            fourth = BuildSession(root).run("profile", command, ["build/stage", "build/public"], cwd=root)
            assert fourth is False and counter.read_text() == "3"

            old_path = os.environ.get("PATH", "")
            os.environ["PATH"] = old_path + os.pathsep + "/different-toolchain"
            environment_changed = BuildSession(root).run("profile", command, ["build/stage", "build/public"], cwd=root)
            assert environment_changed is False and counter.read_text() == "4"
            os.environ["PATH"] = old_path

            (root / "build" / "gsxc").write_bytes(b"compiler-v2")
            tool_changed = BuildSession(root).run("profile", command, ["build/stage", "build/public"], cwd=root)
            assert tool_changed is False and counter.read_text() == "5"

            alternate = root / "alternate"
            alternate.mkdir()
            cwd_changed = BuildSession(root).run("profile", command, ["build/stage", "build/public"], cwd=alternate)
            assert cwd_changed is False and counter.read_text() == "6"

            mutating = [sys.executable, "-c", "from pathlib import Path; Path('src/input.txt').write_text('mid-command')"]
            try:
                BuildSession(root).run("mid-command", mutating, ["build/stage"], cwd=root)
            except RuntimeError as error:
                assert "source or toolchain" in str(error)
            else:
                raise AssertionError("mid-command source mutation was accepted")
            assert "mid-command" not in json.loads(registry.read_text())["commands"]

            failed = [sys.executable, "-c", "raise SystemExit(7)"]
            try:
                BuildSession(root).run("failed", failed, ["build/stage"], cwd=root)
            except subprocess.CalledProcessError as error:
                assert error.returncode == 7
            else:
                raise AssertionError("failed coordinator command unexpectedly passed")
            assert "failed" not in json.loads(registry.read_text())["commands"]

            distinct = BuildSession(root).run("other-profile", command, ["build/stage", "build/public"], cwd=root)
            assert distinct is False and counter.read_text() == "7"
        finally:
            if old is None:
                os.environ.pop("GANDR_WEBSITE_BUILD_SESSION", None)
            else:
                os.environ["GANDR_WEBSITE_BUILD_SESSION"] = old

    # With no session environment, the standalone site builder always runs.
    with tempfile.TemporaryDirectory(prefix="gandr-standalone-", dir=ROOT / "build") as raw:
        root = Path(raw)
        (root / "build").mkdir()
        out = root / "out.txt"
        command = [sys.executable, "-c", "from pathlib import Path; Path(__import__('sys').argv[1]).touch()", str(out)]
        os.environ.pop("GANDR_WEBSITE_BUILD_SESSION", None)
        BuildSession(root).run("standalone", command, ["out.txt"], cwd=root)
        out.unlink()
        BuildSession(root).run("standalone", command, ["out.txt"], cwd=root)
        assert out.is_file()

        isolated = root / "build" / "isolated.txt"
        os.environ["GANDR_COORDINATOR_SECRET"] = "must-not-leak"
        isolated_command = [sys.executable, "-c",
                            "from pathlib import Path; import os,sys; "
                            "Path(sys.argv[1]).write_text(os.getenv('GANDR_COORDINATOR_SECRET', 'missing'))",
                            str(isolated)]
        registry = root / "isolated-session.json"
        os.environ["GANDR_WEBSITE_BUILD_SESSION"] = str(registry)
        BuildSession(root).run("isolated", isolated_command, ["build/isolated.txt"], cwd=root, env={})
        assert isolated.read_text() == "missing"
        os.environ.pop("GANDR_COORDINATOR_SECRET", None)
        os.environ.pop("GANDR_WEBSITE_BUILD_SESSION", None)

    # A pinned tool edit is independent of source/output mutations. Include a
    # symlink so this exercises real interpreter/tool launcher layouts.
    with tempfile.TemporaryDirectory(prefix="gandr-native-tool-", dir=ROOT / "build") as raw:
        root = Path(raw); (root / "build").mkdir(); native = root / ".tools/goose-v2026.5-linux-x64/goose"
        native.parent.mkdir(parents=True); native.write_bytes(b"native-v1")
        actual = root / "build/actual-cc"; actual.write_bytes(b"cc-v1"); actual.chmod(0o755)
        link = root / "build/cc"; link.symlink_to(actual)
        counter=root/'build/count';output=root/'build/output'
        command=[sys.executable,'-c',"from pathlib import Path;import sys;p=Path(sys.argv[1]);c=Path(sys.argv[2]);c.write_text(str(int(c.read_text())+1) if c.exists() else '1');p.write_text('ok')",str(output),str(counter)]
        with patch.dict(os.environ, {"GANDR_WEBSITE_BUILD_SESSION":str(root/'build/session.json'),"GOOSE_CC":str(link)}):
            assert BuildSession(root).run('tool',command,['build/output']) is False
            assert BuildSession(root).run('tool',command,['build/output']) is True
            native.write_bytes(b'native-v2')
            assert BuildSession(root).run('tool',command,['build/output']) is False
            actual.write_bytes(b'cc-v2')
            assert BuildSession(root).run('tool',command,['build/output']) is False
            assert counter.read_text()=='3'
            # Distinct arguments must execute even with the same stage key.
            assert BuildSession(root).run('tool',command+['--profile','other'],['build/output']) is False
            assert counter.read_text()=='4'
            try:
                BuildSession(root).run('omitted',[sys.executable,'-c','pass'],['build/output','build/required.wasm'])
            except RuntimeError as error:
                assert 'required output' in str(error)
            else:raise AssertionError('successful exit hid a required missing artifact')
            assert 'omitted' not in json.loads((root/'build/session.json').read_text())['commands']

    # Execute the actual outer-builder setup twice, stopping before its first
    # child command, to prove inherited registries cannot cross build invocations.
    with tempfile.TemporaryDirectory(prefix='gandr-fresh-session-',dir=ROOT/'build') as raw:
        root=Path(raw);(root/'website').mkdir();entry=root/'website/build.py'
        shutil.copy2(ROOT/'website/build.py',entry);identities=[]
        class StopBeforeBuild(Exception):pass
        def stop(*args,**kwargs):
            identities.append(os.environ['GANDR_WEBSITE_BUILD_SESSION']);raise StopBeforeBuild()
        with patch.dict(os.environ,{'GANDR_WEBSITE_BUILD_SESSION':str(root/'old.json')}), \
             patch.object(sys,'argv',[str(entry)]), patch.object(sys,'path',[str(ROOT/'website'),*sys.path]), \
             patch('subprocess.run',side_effect=stop):
            for _ in range(2):
                try:runpy.run_path(str(entry),run_name='__main__')
                except StopBeforeBuild:pass
        assert len(identities)==2 and identities[0]!=identities[1]
        assert all(Path(p).parent==root/'build' and p!=str(root/'old.json') for p in identities)

    # Normal root launchers must import the website-only helper as well as the
    # direct website entry; --help stops before any build or listener starts.
    for entry in ('website/build.py','scripts/build-reactor.py','scripts/build-site.py'):
        result=subprocess.run([sys.executable,str(ROOT/entry),'--help'],cwd=ROOT,
                              capture_output=True,text=True)
        assert result.returncode==0,(entry,result.stderr)
        assert '--jobs' in result.stdout,(entry,result.stdout)

    print("website build coordination checks passed")


if __name__ == "__main__":
    run()
