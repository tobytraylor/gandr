"""Focused B099 checks for project-local GSX imports."""
from pathlib import Path
import json
import hashlib
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
COMPILER = ROOT / "scripts" / "gsxc"

def run(source: Path, out: Path):
    return subprocess.run([str(COMPILER), str(source), "--out", str(out),
                           "--root", "App", "--namespace", "module_fixture"],
                          capture_output=True, text=True)

with tempfile.TemporaryDirectory(prefix="gandr-b099-") as raw:
    tree = Path(raw); (tree / "shared").mkdir()
    shared = tree / "shared" / "card.gsx"
    shared.write_text("fn Card() { return (<strong>module card</strong>); }\n")
    app = tree / "app.gsx"
    app.write_text('import .shared.card;\nfn App() { return (<main><Card /></main>); }\n')
    out = tree / "out"; result = run(app, out)
    assert result.returncode == 0, result.stderr
    assert "module card" in (out / "module_fixture.goose").read_text()
    first = json.loads((out / "manifest.json").read_text())
    dependency_paths = {item["path"] for item in first["dependencies"]}
    assert str(shared) in dependency_paths and str(app) in dependency_paths
    dependency_hashes = {item["path"]: item["sha256"] for item in first["dependencies"]}
    assert dependency_hashes[str(shared)] == hashlib.sha256(shared.read_bytes()).hexdigest()
    shared.write_bytes(b"fn Card() { return (<strong>module card</strong>); }\r\n")
    result = run(app, out); assert result.returncode == 0, result.stderr
    crlf_manifest = json.loads((out / "manifest.json").read_text())
    crlf_hashes = {item["path"]: item["sha256"] for item in crlf_manifest["dependencies"]}
    assert crlf_hashes[str(shared)] == hashlib.sha256(shared.read_bytes()).hexdigest()
    shared.write_text("fn Card() { return (<strong>changed card</strong>); }\n")
    result = run(app, out); assert result.returncode == 0, result.stderr
    second = json.loads((out / "manifest.json").read_text())
    assert first["sourceSha256"] != second["sourceSha256"]
    assert "changed card" in (out / "module_fixture.goose").read_text()
    # A ternary separator following a bare name is not a namespace qualifier.
    ternary = tree / "ternary.gsx"
    ternary.write_text("fn App() { signal ready = true; signal value = 7; return <p>{ready ? value: 0}</p>; }\n")
    result = run(ternary, tree / "ternary-out")
    assert result.returncode == 0, result.stderr
    # A diamond visits the shared leaf once and exposes the complete graph in
    # the manifest rather than relying on a hash-only cache key.
    leaf = tree / "shared" / "leaf.gsx"
    leaf.write_text("fn Leaf() { return (<em>leaf</em>); }\n")
    (tree / "left.gsx").write_text('import .shared.leaf;\nfn Left() { return (<Leaf />); }\n')
    (tree / "right.gsx").write_text('import .shared.leaf;\nfn Right() { return (<Leaf />); }\n')
    diamond = tree / "diamond.gsx"
    diamond.write_text('import .left;\nimport .right;\nfn App() { return (<main><Left /><Right /></main>); }\n')
    diamond_out = tree / "diamond-out"; result = run(diamond, diamond_out)
    assert result.returncode == 0, result.stderr
    diamond_manifest = json.loads((diamond_out / "manifest.json").read_text())
    assert len(diamond_manifest["dependencies"]) == 4
    cycle_a = tree / "cycle_a.gsx"; cycle_b = tree / "cycle_b.gsx"
    cycle_a.write_text('import .cycle_b;\nfn App() { return (<p>a</p>); }\n')
    cycle_b.write_text('import .cycle_a;\nfn Other() { return (<p>b</p>); }\n')
    result = run(cycle_a, tree / "cycle-out")
    assert result.returncode == 1 and "cyclic GSX module import" in result.stderr
    # Graph failures retain the authored dotted path, including a transitive
    # cycle-closing edge, rather than inheriting the last loaded child source.
    for entry, owner, code in [(cycle_a, cycle_b, "GANDR-M019"), (app, app, "GANDR-M018")]:
        if entry == app:
            app.write_text('import .absent;\nfn App(){return <p>missing</p>;}\n')
        failed = subprocess.run([str(COMPILER), str(entry), "--out", str(out),
                                 "--root", "App", "--namespace", "module_fixture",
                                 "--diagnostics", "json"], capture_output=True, text=True)
        assert failed.returncode == 1
        diagnostic = json.loads(failed.stdout or failed.stderr)
        assert diagnostic["code"] == code and diagnostic["hint"]
        assert diagnostic["help"] == {"path": f"docs/diagnostics/{code}.md"}
        assert diagnostic["location"]["file"] == str(owner)
        assert diagnostic["location"]["line"] == 1
        assert diagnostic["location"]["column"] == 8 and diagnostic["excerpt"]
    unsupported = tree / "unsupported.gsx"
    unsupported.write_text('import package.name;\nfn App() { return (<p>x</p>); }\n')
    # Package-root and ordinary Goose imports are intentionally not accepted
    # by this GSX profile yet.
    assert run(unsupported, tree / "unsupported-out").returncode == 1
    # Markdown remains on the content pipeline; it must not be parsed as a
    # GSX module merely because module loading is enabled for routes.
    layout = tree / "layout.gsx"
    layout.write_text("struct Meta { title: string }\nfn Layout(children: Children, page: Meta) { return (<main><h1>{page.title}</h1>{children}</main>); }\n")
    markdown = tree / "page.md"
    markdown.write_text("---\ntitle: Test\n---\n\n# Hello\n")
    content = subprocess.run([str(COMPILER), str(markdown), "--layout", str(layout),
                              "--root", "Page", "--namespace", "markdown_fixture",
                              "--out", str(tree / "markdown-out")], capture_output=True, text=True)
    assert content.returncode == 0, content.stderr

    # The checked-in example is exercised through both generated targets, not
    # merely inspected as generated source text.
    checked = tree / "checked"; checked.mkdir()
    example = ROOT / "examples" / "modules" / "app.gsx"
    result = subprocess.run([str(COMPILER), str(example), "--out", str(checked),
                             "--root", "App", "--namespace", "modules_example"],
                            capture_output=True, text=True)
    assert result.returncode == 0, result.stderr
    harness = checked / "native.goose"
    math_package = os.path.relpath(ROOT / "examples" / "modules" / "helpers", checked)
    harness.write_text(f"""import std;\nimport os;\nimport math from \"{math_package}\";\nimport modules_example;\nfn main(){{let a=args();var s=modules_example::initial();assert(write_file(a[1],to_bytes([s])));var h:u8[>..]=[];modules_example::html(h,s);print(h);}}\n""")
    native = checked / "native"
    checked_native_result = subprocess.run([str(ROOT / "scripts" / "goose"), "build", "--debug", "-o", str(native), str(harness)],
                   cwd=ROOT, capture_output=True, text=True)
    assert checked_native_result.returncode == 0, checked_native_result.stdout + checked_native_result.stderr
    state_path = checked / "state.bin"
    native_output = subprocess.run([str(native), str(state_path)], capture_output=True, text=True, check=True).stdout
    assert "Ada" in native_output
    wasm_tool = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"
    wasm = checked / "client.wasm"
    subprocess.run([str(wasm_tool / "bin" / "goosew"), str(checked / "client.goose"),
                    "--stdlib", str(wasm_tool / "stdlib-web"), "-O2",
                    "--wasm-max-pages", "256", "-o", str(wasm)],
                   cwd=ROOT, check=True)
    assert wasm.read_bytes()[:4] == b"\0asm"
    subprocess.run(["node", str(ROOT / "tests" / "gsx_modules.mjs"), str(wasm), str(state_path)],
                   cwd=ROOT, check=True)

    package = tree / "messages"; package.mkdir()
    (package / "messages.goose").write_text("""namespace messages;
import std;
enum Locale { en, es }
fn welcome(locale: Locale, arg_name: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    match locale { en => { out.append(\"Hello, \" ); format(out, arg_name); }, es => { out.append(\"Hola, \" ); format(out, arg_name); } }
    return out;
}
fn enabled(flag: bool) -> bool { return flag; }
""")
    i18n_source = tree / "i18n.gsx"
    i18n_source.write_text('import messages from "messages";\nfn App() { signal name = "Ada"; signal flag = true; signal greeting = messages::welcome(messages::Locale.en, name); signal active = messages::enabled(flag); return (<section><button onClick={() => name = "Bea"}>Name</button><button onClick={() => flag = false}>Flag</button><p>{greeting} {active}</p></section>); }\n')
    i18n_out = tree / "i18n-out"
    result = subprocess.run([str(COMPILER), str(i18n_source), "--out", str(i18n_out),
                             "--root", "App", "--namespace", "i18n_fixture"], capture_output=True, text=True)
    assert result.returncode == 0, result.stderr
    i18n_harness = i18n_out / "native.goose"
    i18n_harness.write_text("""import std;\nimport os;\nimport messages from \"../messages\";\nimport i18n_fixture;\nfn main(){let a=args();var s=i18n_fixture::initial();var h:u8[>..]=[];i18n_fixture::html(h,s);assert(find(h,\"Hello, Ada\")>=0);assert(find(h,\"true\")>=0);assert(i18n_fixture::apply(s,0)!=0);h.clear();i18n_fixture::html(h,s);assert(find(h,\"Hello, Bea\")>=0);assert(i18n_fixture::apply(s,1)!=0);h.clear();i18n_fixture::html(h,s);assert(find(h,\"false\")>=0);assert(write_file(a[1],to_bytes([s])));print(h);}\n""")
    i18n_native = i18n_out / "native"
    native_result = subprocess.run([str(ROOT / "scripts" / "goose"), "build", "--debug", "-o", str(i18n_native), str(i18n_harness)], cwd=ROOT, capture_output=True, text=True)
    assert native_result.returncode == 0, native_result.stdout + native_result.stderr
    i18n_state = i18n_out / "state.bin"
    i18n_output = subprocess.run([str(i18n_native), str(i18n_state)], capture_output=True, text=True, check=True).stdout
    assert "Hello, Bea" in i18n_output and "false" in i18n_output
    i18n_tool = ROOT / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"
    i18n_wasm = i18n_out / "client.wasm"
    subprocess.run([str(i18n_tool / "bin" / "goosew"), str(i18n_out / "client.goose"),
                    "--stdlib", str(i18n_tool / "stdlib-web"), "-O2",
                    "--wasm-max-pages", "256", "-o", str(i18n_wasm)], cwd=ROOT, check=True)
    subprocess.run(["node", str(ROOT / "tests" / "gsx_modules.mjs"), str(i18n_wasm), str(i18n_state)], cwd=ROOT, check=True)
    bad_package = tree / "bad"; bad_package.mkdir()
    (bad_package / "bad.goose").write_text("namespace bad;\nextern fn native_only() -> i64 = \"native_only\";\n")
    bad_source = tree / "bad-import.gsx"
    bad_source.write_text('import bad from "bad";\nfn App() { return (<p>bad</p>); }\n')
    bad_result = subprocess.run([str(COMPILER), str(bad_source), "--out", str(tree / "bad-out"),
                                 "--root", "App", "--namespace", "bad_fixture"], capture_output=True, text=True)
    assert bad_result.returncode == 1 and ("extern/native" in bad_result.stderr or "extern/native" in bad_result.stdout), bad_result.stdout + bad_result.stderr
    capability = tree / "capability"; capability.mkdir()
    (capability / "capability.goose").write_text("namespace capability;\nfn read() -> i64 { return embed_file(\"secret\").len; }\n")
    capability_source = tree / "capability-import.gsx"
    capability_source.write_text('import capability from "capability";\nfn App() { return (<p>{capability::read()}</p>); }\n')
    capability_result = subprocess.run([str(COMPILER), str(capability_source), "--out", str(tree / "capability-out"), "--root", "App", "--namespace", "capability_fixture"], capture_output=True, text=True)
    assert capability_result.returncode == 1 and "compile-time capability" in capability_result.stderr
    (capability / "capability.build").write_text("native = true\n")
    (capability / "capability.goose").write_text("namespace capability;\nfn read() -> i64 { return 1; }\n")
    clean_source = tree / "capability-clean.gsx"
    clean_source.write_text('import capability from "capability";\nfn App() { return (<p>ok</p>); }\n')
    sidecar_result = subprocess.run([str(COMPILER), str(clean_source), "--out", str(tree / "sidecar-out"), "--root", "App", "--namespace", "sidecar_fixture"], capture_output=True, text=True)
    assert sidecar_result.returncode == 1 and "sidecars" in sidecar_result.stderr, sidecar_result.stdout + sidecar_result.stderr
print("B099 GSX module checks passed.")
