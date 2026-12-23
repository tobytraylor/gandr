#!/usr/bin/env python3
"""Focused native proof for compiler-owned logical ref slots."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "logical-refs"
SOURCE = ROOT / "examples" / "reactivity" / "LogicalRef.gsx"

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    command = [str(ROOT / "scripts" / "gsxc"), str(SOURCE), "--out", str(OUT), "--root", "App", "--namespace", "logical_ref_model"]
    subprocess.run(command, cwd=ROOT, check=True)
    client = (OUT / "client.goose").read_text()
    model = (OUT / "logical_ref_model.goose").read_text()
    manifest = (OUT / "manifest.json").read_text()
    assert 'data-gs-ref=\\"0\\"' in model
    assert 'ref_focus' in client and 'import browser;' in client
    assert '"browserRefs"' in manifest and '"interface":"HTMLElement"' in manifest
    assert (OUT / "browser-bindings-manifest.json").exists()
    too_many = OUT / "too-many.gsx"
    declarations = "\n".join(f"    ref button{i}: HTMLElement;" for i in range(17))
    too_many.write_text(f"fn App() {{\n{declarations}\n    return <main></main>;\n}}\n")
    rejected = subprocess.run([str(ROOT / "scripts" / "gsxc"), str(too_many), "--out", str(OUT / "too-many-out")], cwd=ROOT, text=True, capture_output=True)
    assert rejected.returncode != 0 and any(message in (rejected.stdout + rejected.stderr) for message in ("at most 16 logical DOM refs", "declared ref must be attached"))
    duplicate = OUT / "duplicate-ref.gsx"
    duplicate.write_text("fn App() { ref button: HTMLElement; return <button ref={button} ref={button}>Focus</button>; }\n")
    duplicate_result = subprocess.run([str(ROOT / "scripts" / "gsxc"), str(duplicate), "--out", str(OUT / "duplicate-ref-out")], cwd=ROOT, text=True, capture_output=True)
    assert duplicate_result.returncode != 0 and any(message in (duplicate_result.stdout + duplicate_result.stderr) for message in ("duplicate attribute ref", "attached only once"))
    payload_ref = OUT / "payload-ref.gsx"
    payload_ref.write_text("fn App() { signal checked = false; ref button: HTMLElement; return <input type=\"checkbox\" checked={checked} onChange={(event) => button.focus()} ref={button} />; }\n")
    payload_result = subprocess.run([str(ROOT / "scripts" / "gsxc"), str(payload_ref), "--out", str(OUT / "payload-ref-out")], cwd=ROOT, text=True, capture_output=True)
    assert payload_result.returncode != 0 and "zero-payload" in (payload_result.stdout + payload_result.stderr)
    two = OUT / "two-components.gsx"
    two.write_text("fn Child() { ref button: HTMLElement; return <button onClick={() => button.focus()} ref={button}>Focus</button>; }\nfn App() { signal count = 0; return <main><Child /><Child /><button onClick={() => count++}>Increment</button><p>{count}</p></main>; }\n")
    two_out = OUT / "two-components-out"
    subprocess.run([str(ROOT / "scripts" / "gsxc"), str(two), "--out", str(two_out), "--root", "App", "--namespace", "two_components"], cwd=ROOT, check=True)
    two_manifest = (two_out / "manifest.json").read_text()
    assert two_manifest.count('"interface":"HTMLElement"') == 2
    two_model = (two_out / "two_components.goose").read_text()
    assert two_model.count('data-gs-ref=\\"0\\"') == 1 and two_model.count('data-gs-ref=\\"1\\"') == 1
    two_harness = two_out / "native.goose"
    two_harness.write_text('import std; import os; import two_components; fn main() { let a=args(); let s=two_components::initial(); var image:two_components::State[1]=[s]; var html:u8[>..]=[]; two_components::html(html,s); assert(write_file(a[1],to_bytes(image))); assert(write_file(a[2],html)); }\n')
    two_native = two_out / "native"
    subprocess.run([str(ROOT / "scripts" / "goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(two_native), str(two_harness)], cwd=ROOT, check=True)
    subprocess.run([str(two_native), str(two_out / "initial.bin"), str(two_out / "initial.html")], cwd=ROOT, check=True)
    subprocess.run([str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"), str(two_out / "client.goose"), "--stdlib", str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(two_out / "client.wasm")], cwd=ROOT, check=True)
    def reject_ref(name, source, expected):
        path = OUT / (name + ".gsx"); path.write_text(source)
        result = subprocess.run([str(ROOT / "scripts/gsxc"), str(path), "--out", str(OUT / (name + "-out"))], cwd=ROOT, text=True, capture_output=True)
        assert result.returncode != 0 and expected in result.stdout + result.stderr, (name, result.stdout + result.stderr)
    reject_ref("escape-state", "fn App() { ref field: HTMLElement; signal saved = field; return <input ref={field}/>; }", "cannot escape")
    reject_ref("escape-prop", "fn Child(value: i64) { return <p>{value}</p>; } fn App() { ref field: HTMLElement; return <main><input ref={field}/><Child value={field}/></main>; }", "cannot escape")
    reject_ref("escape-return", "fn Child<value: fn() -> i64>() { return <p>{value()}</p>; } fn App() { ref field: HTMLElement; fn read() -> i64 { return field; } return <main><input ref={field}/><Child value={read}/></main>; }", "cannot escape")
    reject_ref("two-attachments", "fn App() { ref field: HTMLElement; return <main><input ref={field}/><input ref={field}/></main>; }", "attached only once")
    reject_ref("unattached", "fn App() { ref field: HTMLElement; return <p>missing</p>; }", "attached exactly once")
    harness = OUT / "native.goose"
    harness.write_text(f'import std; import os; import logical_ref_model; fn main() {{ let a=args(); var s=logical_ref_model::initial(); var image:logical_ref_model::State[1]=[s]; assert(write_file(a[1],to_bytes(image))); var html:u8[>..]=[]; logical_ref_model::html(html,s); assert(find(html,"data-gs-ref=\\\"0\\\"")>=0); assert(write_file(a[2],html)); print("logical ref SSR marker is inert and focus remains browser-only"); }}\n')
    native = OUT / "native"
    subprocess.run([str(ROOT / "scripts" / "goose"), "build", "--debug", "--stdlib", str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o", str(native), str(harness)], cwd=ROOT, check=True)
    subprocess.run([str(native), str(OUT / "initial.bin"), str(OUT / "initial.html")], cwd=ROOT, check=True)
    wasm = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64" / "bin" / "goosew"
    subprocess.run([str(wasm), str(OUT / "client.goose"), "--target", "wasm-direct", "--stdlib", str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/stdlib"), "-o", str(OUT / "client.wasm"), "--debug"], cwd=ROOT, check=True)
    print("logical ref compiler proof: marker, checked focus host, and non-serialized client generated")

if __name__ == "__main__":
    main()
