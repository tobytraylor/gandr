#!/usr/bin/env python3
"""M016/M017 imported-module package guides and valid default proof."""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE_ROOT = ROOT / "examples/tooling/module-packages"
WASM_TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"


def snapshot(path: Path) -> dict[str, bytes]:
    return {str(p.relative_to(path)): p.read_bytes() for p in path.rglob("*") if p.is_file()}


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-module-package-guides-", dir=ROOT / "build") as raw:
        work = Path(raw); tree = work / "module-packages"; shutil.copytree(SOURCE_ROOT, tree); out = work / "out"
        for helper in (tree / "named" / "named.goose", tree / "sidecar" / "sidecar.goose", tree / "portable" / "portable.goose"):
            checked = subprocess.run([str(ROOT / "scripts/goose"), "check", str(helper)], cwd=ROOT, text=True, capture_output=True)
            assert checked.returncode == 0, checked.stdout + checked.stderr

        good = subprocess.run([str(ROOT / "scripts/gsxc"), str(tree / "Correct.gsx"), "--namespace", "module_packages", "--out", str(out)], cwd=ROOT, text=True, capture_output=True)
        assert good.returncode == 0, good.stdout + good.stderr
        fixture = out / "native_probe.goose"
        fixture.write_text(f'''import std;
import os;
import portable from "{(tree / "portable").as_posix()}";
import module_packages;
fn main() {{ let state=module_packages::initial(); assert(module_packages::valid(state)); var html:u8[>..]=[]; module_packages::html(html,state); assert(find(html,"42")>=0); let argv=args(); assert(write_file(argv[1],to_bytes([state]))); assert(write_file(argv[2],html)); print("PASS module package native"); }}
''')
        native = out / "native_probe"
        subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(fixture)], cwd=ROOT, check=True)
        result = subprocess.run([str(native), str(out / "state.bin"), str(out / "initial.html")], cwd=ROOT, text=True, capture_output=True)
        assert result.returncode == 0 and "PASS module package native" in result.stdout, result.stdout + result.stderr

        sidecar_probe = work / "sidecar_probe.goose"
        sidecar_probe.write_text(f'''import std;
import sidecar from "{(tree / "sidecar").as_posix()}";
fn main() {{ assert(sidecar::value(41)==42); print("PASS native sidecar helper"); }}
''')
        sidecar_binary = work / "sidecar_probe"
        subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(sidecar_binary), str(sidecar_probe)], cwd=ROOT, check=True)
        sidecar_run = subprocess.run([str(sidecar_binary)], cwd=ROOT, text=True, capture_output=True)
        assert sidecar_run.returncode == 0 and "PASS native sidecar helper" in sidecar_run.stdout, sidecar_run.stdout + sidecar_run.stderr

        portable = out / "portable_probe.goose"
        portable.write_text(f'''import std;
import portable from "{(tree / "portable").as_posix()}";
import module_packages;
fn main() {{ let state=module_packages::initial(); assert(module_packages::valid(state)); var html:u8[>..]=[]; module_packages::html(html,state); assert(find(html,"42")>=0); print("PASS module package Wasm"); }}
''')
        subprocess.run([str(WASM_TOOL / "bin/goosew"), str(portable), "--stdlib", str(WASM_TOOL / "stdlib-web"), "-O2", "-o", str(out / "probe.wasm")], cwd=ROOT, check=True)
        subprocess.run(["node", str(ROOT / "tests/imported_module_package_guides.mjs"), str(out)], cwd=ROOT, check=True)
        before = snapshot(out)

        for name, code, helper_file, line, marker in (("Namespace.gsx", "GANDR-M016", "named.goose", 1, "namespace"), ("Sidecar.gsx", "GANDR-M017", "sidecar.goose", 1, ".build")):
            result = subprocess.run([str(ROOT / "scripts/gsxc"), str(tree / name), "--namespace", "module_packages", "--out", str(out), "--diagnostics", "json"], cwd=ROOT, text=True, capture_output=True)
            assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
            diagnostic = json.loads(result.stdout)
            assert diagnostic["code"] == code, diagnostic
            assert diagnostic["help"] == {"path": f"docs/diagnostics/{code}.md"}, diagnostic
            assert diagnostic["location"]["file"].endswith(helper_file), diagnostic
            helper = tree / ("named/named.goose" if code == "GANDR-M016" else "sidecar/sidecar.goose")
            assert Path(diagnostic["location"]["file"]).resolve() == helper.resolve(), diagnostic
            namespace = "wrong" if code == "GANDR-M016" else "sidecar"
            assert diagnostic["location"]["line"] == line and diagnostic["location"]["column"] == helper.read_text().splitlines()[line - 1].index(namespace) + 1, diagnostic
            assert diagnostic["location"]["columnUnit"] == "unicode-codepoint", diagnostic
            assert marker in diagnostic["hint"], diagnostic
            assert snapshot(out) == before, f"{name} changed last valid output"

        repeated = tree / "repeated/repeated.goose"
        authored = repeated.read_text()
        for first, second in (("repeated", "repeated"), ("other", "repeated"), ("repeated", "other")):
            repeated.write_bytes((f'namespace {first};\r\n\r\nnamespace // π 🪿\r\n    {second};\r\n' + "fn value" + authored.split("fn value", 1)[1]).encode())
            native_rejection = subprocess.run([str(ROOT / "scripts/goose"), "check", str(repeated)], cwd=ROOT, text=True, capture_output=True)
            assert native_rejection.returncode != 0 and "namespace declared twice" in native_rejection.stderr, native_rejection.stdout + native_rejection.stderr
            result = subprocess.run([str(ROOT / "scripts/gsxc"), str(tree / "RepeatedNamespace.gsx"), "--namespace", "module_packages", "--out", str(out), "--diagnostics", "json"], cwd=ROOT, text=True, capture_output=True)
            assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
            diagnostic = json.loads(result.stdout)
            assert diagnostic["code"] == "GANDR-M016" and "more than once" in diagnostic["message"], diagnostic
            assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M016.md"}, diagnostic
            assert "once" in diagnostic["hint"], diagnostic
            assert Path(diagnostic["location"]["file"]).resolve() == repeated.resolve(), diagnostic
            assert diagnostic["location"]["line"] == 4, diagnostic
            assert diagnostic["location"]["column"] == repeated.read_text().splitlines()[3].rindex(second) + 1, diagnostic
            assert diagnostic["location"]["columnUnit"] == "unicode-codepoint", diagnostic
            assert snapshot(out) == before, "repeated namespace changed last valid output"

        missing = tree / "missing"
        missing.mkdir()
        (missing / "missing.goose").write_bytes('// 🪿 helper without namespace\r\n\r\nfn value(base:i64)->i64 { return base+1; }\r\n'.encode())
        missing_app = tree / "Missing.gsx"
        missing_app.write_text('import missing from "./missing"; fn App(){ return <p/>; }\n')
        result = subprocess.run([str(ROOT / "scripts/gsxc"), str(missing_app), "--namespace", "module_packages", "--out", str(out), "--diagnostics", "json"], cwd=ROOT, text=True, capture_output=True)
        assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
        diagnostic = json.loads(result.stdout)
        assert diagnostic["code"] == "GANDR-M016", diagnostic
        assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M016.md"}, diagnostic
        assert Path(diagnostic["location"]["file"]).resolve() == (missing / "missing.goose").resolve(), diagnostic
        assert diagnostic["location"]["line"] == 1 and diagnostic["location"]["column"] == 1, diagnostic
        assert diagnostic["excerpt"]["text"] == "// 🪿 helper without namespace", diagnostic
        assert snapshot(out) == before, "missing namespace changed last valid output"
        missing_app.write_text('// caller padding that must not shift an imported helper diagnostic\n' + missing_app.read_text())
        shifted = subprocess.run([str(ROOT / "scripts/gsxc"), str(missing_app), "--namespace", "module_packages", "--out", str(out), "--diagnostics", "json"], cwd=ROOT, text=True, capture_output=True)
        assert shifted.returncode != 0 and not shifted.stderr, shifted.stdout + shifted.stderr
        shifted_diagnostic = json.loads(shifted.stdout)
        assert shifted_diagnostic["location"] == diagnostic["location"] and shifted_diagnostic["excerpt"] == diagnostic["excerpt"], shifted_diagnostic
        assert snapshot(out) == before, "changed caller shifted or replaced last valid output"

        for code in ("GANDR-M016", "GANDR-M017"):
            guide = (ROOT / "docs/diagnostics" / f"{code}.md").read_text()
            assert len(re.findall(r"```goose[^\n]*\n.*?```", guide, re.DOTALL)) == (2 if code == "GANDR-M016" else 1), code
    print("PASS M016/M017 module package guides, sidecar/native and Wasm proof")


if __name__ == "__main__":
    main()
