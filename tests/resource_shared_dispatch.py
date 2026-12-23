"""Shared nominal consume/cleanup operation dispatch proof."""
from pathlib import Path
import os
import subprocess

root = Path(__file__).resolve().parents[1]
out = root / "build" / "resource-shared-dispatch"
out.mkdir(parents=True, exist_ok=True)
tool = root / ".tools" / "goose-to-wasm-v2026.6-10-linux-x64"

for label, source in (("first", "SharedFirst.gsx"), ("second", "SharedSecond.gsx"), ("overloaded", "SharedOverloaded.gsx"), ("cross-first", "SharedCrossArityFirst.gsx"), ("cross-second", "SharedCrossAritySecond.gsx")):
    namespace = "shared_" + label.replace("-", "_")
    generated = out / label
    subprocess.run([
        str(root / "scripts" / "gsxc"), str(root / "tests" / "fixtures" / "resource-contract" / source),
        "--out", str(generated), "--root", "App", "--namespace", namespace,
    ], cwd=root, check=True)
    proof = generated / "proof.goose"
    expected = "44" if label in ("cross-first", "cross-second") else ("33" if label == "overloaded" else ("22" if label == "first" else "11"))
    other = "" if label in ("overloaded", "cross-first", "cross-second") else ("11" if label == "first" else "22")
    proof.write_text(f'''import std;
import shared from "../../../tests/fixtures/resource-contract";
import {namespace};
fn main() {{
    var html:u8[>..]=[];
    assert({namespace}::render(html));
    assert(find(html, "{expected}")>=0);
    {f'assert(find(html, "{other}")>=0);' if other else ''}
    print("PASS shared nominal dispatch {label} declaration order");
}}
''')
    native = generated / "proof"
    subprocess.run([str(root / "scripts" / "goose"), "build", "--debug", "-o", str(native), str(proof)], cwd=root, check=True)
    result = subprocess.run([str(native)], cwd=root, text=True, capture_output=True, check=True)
    assert "PASS shared nominal dispatch" in result.stdout
    wasm = generated / "proof.wasm"
    subprocess.run([
        str(tool / "bin" / "goosew"), str(proof), "--stdlib", str(tool / "stdlib-web"),
        "-O2", "--wasm-max-pages", "128", "-o", str(wasm),
    ], cwd=root, check=True)
    harness = root / "tests" / "resource_shared_dispatch.mjs"
    env = os.environ | {"RESOURCE_SHARED_WASM": str(wasm), "RESOURCE_SHARED_LABEL": label}
    subprocess.run(["node", str(harness)], cwd=root, env=env, check=True)

print("shared resource consume/cleanup dispatch passed both declaration orders")

for label, source, expected in (
    ("wrong-nominal", "SharedWrongNominal.gsx", "resource handle escapes its synchronous owner"),
    ("role-ambiguous", "SharedRoleAmbiguous.gsx", "consume and cleanup cannot use the same adapter overload"),
):
    rejected = subprocess.run([
        str(root / "scripts" / "gsxc"), str(root / "tests" / "fixtures" / "resource-contract" / source),
        "--out", str(out / label), "--root", "App",
    ], cwd=root, text=True, capture_output=True)
    assert rejected.returncode != 0, (label, rejected.stdout, rejected.stderr)
    assert expected in rejected.stderr, (label, rejected.stderr)
print("shared resource dispatch rejects wrong nominal and ambiguous role cases")

cleanup_generated = out / "cleanup"
subprocess.run([
    str(root / "scripts" / "gsxc"), str(root / "tests" / "fixtures" / "resource-contract" / "SharedCleanup.gsx"),
    "--out", str(cleanup_generated), "--root", "App", "--namespace", "shared_cleanup",
], cwd=root, check=True)
cleanup_proof = cleanup_generated / "proof.goose"
cleanup_proof.write_text('''import std;
import shared from "../../../tests/fixtures/resource-contract";
import shared_cleanup;
fn main() {
    var html:u8[>..]=[];
    assert(shared_cleanup::render(html));
    assert(find(html, "22")>=0);
    assert(shared::closes == 1);
    print("PASS shared nominal cleanup dispatch");
}
''')
cleanup_native = cleanup_generated / "proof"
subprocess.run([str(root / "scripts" / "goose"), "build", "--debug", "-o", str(cleanup_native), str(cleanup_proof)], cwd=root, check=True)
assert "PASS shared nominal cleanup dispatch" in subprocess.run([str(cleanup_native)], cwd=root, text=True, capture_output=True, check=True).stdout
cleanup_wasm = cleanup_generated / "proof.wasm"
subprocess.run([
    str(tool / "bin" / "goosew"), str(cleanup_proof), "--stdlib", str(tool / "stdlib-web"),
    "-O2", "--wasm-max-pages", "128", "-o", str(cleanup_wasm),
], cwd=root, check=True)
env = os.environ | {"RESOURCE_SHARED_WASM": str(cleanup_wasm), "RESOURCE_SHARED_LABEL": "cleanup"}
subprocess.run(["node", str(root / "tests" / "resource_shared_dispatch.mjs")], cwd=root, env=env, check=True)
print("shared resource cleanup dispatch passed native and Wasm")

alias_generated = out / "alias-capacity"
subprocess.run([
    str(root / "scripts" / "gsxc"), str(root / "tests" / "fixtures" / "resource-contract" / "SharedAliasCapacity.gsx"),
    "--out", str(alias_generated), "--root", "App", "--namespace", "shared_alias_capacity",
], cwd=root, check=True)
alias_proof = alias_generated / "proof.goose"
alias_proof.write_text('''import std;
import shared from "../../../tests/fixtures/resource-contract";
import shared_alias_capacity;
fn main() {
    var html:u8[>..]=[];
    assert(shared_alias_capacity::render(html));
    assert(find(html, "22")>=0 && find(html, "11")>=0);
    assert(shared::closes == 0);
    print("PASS per-contract alias capacity retained");
}
''')
alias_native = alias_generated / "proof"
subprocess.run([str(root / "scripts" / "goose"), "build", "--debug", "-o", str(alias_native), str(alias_proof)], cwd=root, check=True)
assert "PASS per-contract alias capacity retained" in subprocess.run([str(alias_native)], cwd=root, text=True, capture_output=True, check=True).stdout
print("shared resource per-contract alias capacity passed")
