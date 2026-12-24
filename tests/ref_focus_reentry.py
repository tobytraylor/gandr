#!/usr/bin/env python3
"""B011 focused compiler/native preparation and bridge proof orchestration."""
from pathlib import Path
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "examples" / "reactivity" / "RefFocusReentry.gsx"
OUT = Path(os.environ.get("GANDR_REF_FOCUS_REENTRY_OUT", ROOT / "build" / "ref-focus-reentry"))


def run(command, **kwargs):
    return subprocess.run(command, cwd=ROOT, check=True, **kwargs)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    run([str(ROOT / "scripts" / "gsxc"), str(SOURCE), "--out", str(OUT),
         "--root", "App", "--namespace", "ref_focus_reentry_model"])
    manifest = json.loads((OUT / "manifest.json").read_text())
    assert manifest["root"] == "App"
    assert len(manifest.get("browserRefs", [])) == 2
    assert [ref["slot"] for ref in manifest["browserRefs"]] == [0, 1]
    assert len(manifest.get("events", [])) == 6
    assert all(event.get("instructions") for event in manifest["events"])
    model = (OUT / "ref_focus_reentry_model.goose").read_text()
    client = (OUT / "client.goose").read_text()
    assert model.count('data-gs-ref=\\"0\\"') == 1
    assert model.count('data-gs-ref=\\"1\\"') == 1
    assert client.count("!ref_focus(") == 2
    assert (OUT / "bindings.js").exists() and (OUT / "browser-host.js").exists()

    harness = OUT / "native.goose"
    harness.write_text(
        'import std; import os; import ref_focus_reentry_model; '
        'fn main() { let a=args(); var s=ref_focus_reentry_model::initial(); '
        'var image:ref_focus_reentry_model::State[1]=[s]; var html:u8[>..]=[]; '
        'ref_focus_reentry_model::html(html,s); '
        'assert(write_file(a[1],to_bytes(image))); assert(write_file(a[2],html)); '
        'assert(find(html,"data-gs-ref=\\\"0\\\"")>=0); '
        'assert(find(html,"data-gs-ref=\\\"1\\\"")>=0); '
        'print("ref focus reentry SSR image ready"); }\n'
    )
    native = OUT / "native"
    run([str(ROOT / "scripts" / "goose"), "build", "--debug", "--stdlib",
         str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(native),
         str(harness)])
    run([str(native), str(OUT / "initial.bin"), str(OUT / "initial.html")])
    wasm = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64" / "bin" / "goosew"
    run([str(wasm), str(OUT / "client.goose"), "--target", "wasm-direct",
         "--stdlib", str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/stdlib"),
         "-O2", "-o", str(OUT / "client.wasm"), "--debug"])
    if os.environ.get("B011_PREPARE_ONLY") != "1":
        browser = ROOT / "tests" / "ref_focus_reentry.mjs"
        if not browser.exists():
            raise FileNotFoundError(browser)
        run(["node", str(browser)], env={**os.environ, "GANDR_REF_FOCUS_REENTRY_OUT": str(OUT)})
    else:
        print("B011 ref-focus generated/native/O2 preparation PASS; browser proof skipped by B011_PREPARE_ONLY=1")


if __name__ == "__main__":
    main()
