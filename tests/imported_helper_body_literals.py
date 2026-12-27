#!/usr/bin/env python3
"""Guard quoted helper-body literals from module scanner false positives."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE_ROOT = ROOT / "examples/tooling/helper-literals"
WASM_TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
SUPPORT = ROOT / "examples/async/capabilities.goose"
ENV = {**os.environ, "GANDR_PROJECT_ROOT": str(ROOT), "GANDR_REPO_ROOT": str(ROOT)}


def run(cmd, **kwargs):
    return subprocess.run(cmd, cwd=ROOT, text=True, check=True, **kwargs)


def snapshot(directory: Path) -> dict[str, bytes]:
    return {str(path.relative_to(directory)): path.read_bytes()
            for path in directory.rglob("*") if path.is_file()}


def main() -> None:
    compiler = ROOT / "scripts/gsxc"
    with tempfile.TemporaryDirectory(prefix="gandr-helper-literals-", dir=ROOT / "build") as raw:
        work = Path(raw); tree = work / "helper-literals"; shutil.copytree(SOURCE_ROOT, tree)
        labels_out = work / "labels-out"
        result = subprocess.run([str(compiler), str(tree / "Labels.gsx"), "--namespace", "helper_literals", "--out", str(labels_out)], cwd=ROOT, env=ENV, text=True, capture_output=True)
        assert result.returncode == 0, result.stdout + result.stderr
        compiler = ROOT / "build/gsxc"  # Prepared once for all remaining source cases.
        labels_probe = labels_out / "labels_probe.goose"
        labels_probe.write_text(f'''import std;
import os;
import helpers from "{(tree / "helpers").as_posix()}";
import helper_literals;
fn main() {{ let state=helper_literals::initial(); assert(helper_literals::valid(state)); var html:u8[>..]=[]; helper_literals::html(html,state); assert(find(html,"embed_file")>=0 && find(html,"embed_shader")>=0 && find(html,"embed")>=0 && find(html,"compile")>=0 && find(html,"&lt;eof&gt;")>=0 && find(html,"{{")>=0 && find(html,"}}")>=0 && find(html,"π 🪿")>=0); let argv=args(); assert(write_file(argv[1],html)); print("PASS quoted helper literals native"); }}
''')
        labels_binary = labels_out / "labels_probe"
        run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(labels_binary), str(labels_probe)])
        checked = subprocess.run([str(labels_binary), str(labels_out / "labels.html")], cwd=ROOT, env=ENV, text=True, capture_output=True)
        assert checked.returncode == 0 and "PASS quoted helper literals native" in checked.stdout, checked.stdout + checked.stderr

        labels_wasm = labels_out / "labels_wasm.goose"
        labels_wasm.write_text('''import std;
import helpers from "PLACEHOLDER";
import helper_literals;
fn main() { let state=helper_literals::initial(); assert(helper_literals::valid(state)); var html:u8[>..]=[]; helper_literals::html(html,state); assert(find(html,"embed_file")>=0 && find(html,"embed_shader")>=0 && find(html,"embed")>=0 && find(html,"compile")>=0 && find(html,"&lt;eof&gt;")>=0 && find(html,"{")>=0 && find(html,"}")>=0 && find(html,"π 🪿")>=0); print("PASS quoted helper literals Wasm"); }
'''.replace('PLACEHOLDER', (tree / "helpers").as_posix()))
        run([str(WASM_TOOL / "bin/goosew"), str(labels_wasm), "--stdlib", str(WASM_TOOL / "stdlib-web"), "-O2", "-o", str(labels_out / "labels.wasm")])
        run(["node", str(ROOT / "tests/imported_helper_body_literals.mjs"), str(labels_out), "labels"])

        async_out = work / "async-out"
        result = subprocess.run([str(compiler), str(tree / "Async.gsx"), "--async", "--support", str(SUPPORT), "--namespace", "helper_literals_async", "--out", str(async_out)], cwd=ROOT, env=ENV, text=True, capture_output=True)
        assert result.returncode == 0, result.stdout + result.stderr
        async_probe = async_out / "async_probe.goose"
        async_probe.write_text(f'''import std;
import helper_literals_async;
import async_tasks from "{(ROOT / "packages/runtime/tasks").as_posix()}";
import scalar from "{(tree / "scalar").as_posix()}";
namespace q=async_tasks;
fn complete_one(m:helper_literals_async::Program&, work:const q::Work&, value:i64) {{ var body:u8[>..]=[]; format(body,value); assert(helper_literals_async::complete(m,work.ticket,200,body)); }}
fn main() {{ var m=helper_literals_async::begin(41); let first,ok=q::take_work(m.scope); assert(ok && first.kind==q::START && first.request.key==41); complete_one(m,first,41); let second,ok2=q::take_work(m.scope); assert(ok2 && second.kind==q::START && second.request.key==2); complete_one(m,second,2); assert(m.outcome.status==q::SUCCEEDED && m.outcome.value==51); print("PASS quoted helper literals async native"); }}
''')
        async_binary = async_out / "async_probe"
        run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(async_binary), str(async_probe)])
        checked = subprocess.run([str(async_binary)], cwd=ROOT, env=ENV, text=True, capture_output=True)
        assert checked.returncode == 0 and "PASS quoted helper literals async native" in checked.stdout, checked.stdout + checked.stderr
        run([str(WASM_TOOL / "bin/goosew"), str(async_probe), "--stdlib", str(WASM_TOOL / "stdlib-web"), "-O2", "-o", str(async_out / "async.wasm")])
        run(["node", str(ROOT / "tests/imported_helper_body_literals.mjs"), str(async_out), "async"])

        markers = ("embed_file", "embed_shader", "embed", "compile", "<eof>", "{", "}", "π 🪿", "/*", "*/", "/* compile {", "*/ }")
        case = work / "quoted-markers"
        case.mkdir()
        helper = case / "helper.goose"
        marker_bindings = "\n".join(f'    let marker_{index:02d}="{marker}";' for index, marker in enumerate(markers))
        helper.write_text(f'namespace helper;\nfn value()->i64 {{\n{marker_bindings}\n    return 1;\n}}\n')
        app = case / "App.gsx"; app.write_text('import helper from "./helper"; fn App(){ return <p>{helper::value()}</p>; }\n')
        run([str(ROOT / "scripts/goose"), "check", str(helper)])
        good = subprocess.run([str(compiler), str(app), "--namespace", "quoted_literal", "--out", str(case / "out")], cwd=ROOT, env=ENV, text=True, capture_output=True)
        assert good.returncode == 0, (markers, good.stdout, good.stderr)

        before_bad = snapshot(labels_out)
        for directory, alias, code, message in (("capability", "capability", "GANDR-M006", "compile-time capability"), ("unterminated", "unterminated", "GANDR-M005", "unterminated")):
            app = tree / (directory + ".gsx"); app.write_text(f'import {alias} from "./{directory}/{alias}"; fn App(){{return <p/>;}}\n')
            result = subprocess.run([str(compiler), str(app), "--namespace", "helper_literals", "--out", str(labels_out), "--diagnostics", "json"], cwd=ROOT, env=ENV, text=True, capture_output=True)
            assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
            diagnostic = json.loads(result.stdout); assert diagnostic["code"] == code and message in diagnostic["message"].lower(), diagnostic
            assert diagnostic["help"] == {"path": f"docs/diagnostics/{code}.md"}, diagnostic
            assert diagnostic["location"]["file"].endswith(f"{alias}.goose"), diagnostic
            if code == "GANDR-M006":
                line = (tree / directory / f"{alias}.goose").read_text().splitlines()[2]
                assert diagnostic["location"]["line"] == 3, diagnostic
                assert diagnostic["location"]["column"] == line.rindex("embed_file") + 1, diagnostic
            assert snapshot(labels_out) == before_bad

        unfinished = tree / "unfinished/unfinished.goose"
        authored = unfinished.read_text()
        for body in (authored, authored.replace("/* compile", "/* outer /* inner */ compile")):
            unfinished.write_bytes(body.replace("\n", "\r\n").encode())
            native_rejection = subprocess.run([str(ROOT / "scripts/goose"), "check", str(unfinished)], cwd=ROOT, env=ENV, text=True, capture_output=True)
            assert native_rejection.returncode != 0 and "unterminated /* comment" in native_rejection.stderr, native_rejection.stdout + native_rejection.stderr
            result = subprocess.run([str(compiler), str(tree / "UnterminatedComment.gsx"), "--namespace", "helper_literals", "--out", str(labels_out), "--diagnostics", "json"], cwd=ROOT, env=ENV, text=True, capture_output=True)
            assert result.returncode != 0 and not result.stderr, result.stdout + result.stderr
            diagnostic = json.loads(result.stdout)
            assert diagnostic["code"] == "GANDR-M005" and "block comment" in diagnostic["message"], diagnostic
            assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M005.md"}, diagnostic
            assert Path(diagnostic["location"]["file"]).resolve() == unfinished.resolve(), diagnostic
            assert diagnostic["location"]["line"] == 4 and diagnostic["location"]["column"] == 5, diagnostic
            assert "*/" in diagnostic["hint"], diagnostic
            assert snapshot(labels_out) == before_bad
    print("PASS quoted helper body literals, nested block comments, async calls and capability guards")


if __name__ == "__main__":
    main()
