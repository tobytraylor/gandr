#!/usr/bin/env python3
"""Build the bounded search bundle from the public rendered-content export.

The page exporter is Goose-owned (`tools/search-pages.goose`); this script only
orchestrates the Goose content exporter and index builder.  It deliberately
accepts the exporter manifest rather than walking website sources, so the
published index is tied to the exact public render and its source hashes.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / "extensions/search"
OUT = ROOT / "build/packages/search"


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def sha_bytes(value: bytes) -> str:
    return hashlib.sha256(value).hexdigest()


def content_hash(path: Path) -> str:
    if path.is_file():
        return sha(path)
    digest = hashlib.sha256()
    for child in sorted(p for p in path.rglob("*") if p.is_file()):
        digest.update(str(child.relative_to(path)).encode())
        digest.update(bytes.fromhex(sha(child)))
    return digest.hexdigest()


def artifact_ok(root: Path, relative: str, expected: str) -> bool:
    path = root / relative
    return path.is_file() and sha(path) == expected


def display_path(path: Path) -> str:
    try:
        return str(path.relative_to(ROOT))
    except ValueError:
        return str(path)


def bootstrap_goose(source: Path, output: Path, extra_inputs: tuple[Path, ...] = ()) -> None:
    stdlib = ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"
    subprocess.run([
        "python3", str(ROOT / "scripts/compiler_bootstrap.py"),
        "--output", str(output), "--input", str(source),
        *[part for path in extra_inputs for part in ("--input", str(path))],
        "--input", str(ROOT / "scripts/goose"),
        "--input", str(ROOT / "scripts/compiler_bootstrap.py"),
        "--tool", str(ROOT / ".tools/goose-v2026.6-linux-x64/goose"),
        "--tool", str(stdlib), "--", str(ROOT / "scripts/goose"), "build",
        "--debug", "--stdlib", str(stdlib), "-o", "{output}", str(source),
    ], cwd=ROOT, check=True)


def build_inputs(manifest_bytes: bytes, rendered: list, verify_wasm: bool) -> dict:
    inputs = {
        "contentManifest": sha_bytes(manifest_bytes),
        "renderedPages": [page["htmlSha256"] for page in rendered],
        "builderSource": sha(ROOT / "tools/search-build.goose"),
        "querySource": content_hash(PACKAGE / "src"),
        "bootstrapSource": sha(ROOT / "scripts/compiler_bootstrap.py"),
        "nativeFixture": sha(PACKAGE / "tests/query.goose"),
        "buildScript": sha(Path(__file__)),
        "gooseLauncher": sha(ROOT / "scripts/goose"),
        "gooseCompiler": content_hash(ROOT / ".tools/goose-v2026.6-linux-x64/goose"),
        "nativeStdlib": content_hash(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"),
        "verifyWasm": verify_wasm,
    }
    if verify_wasm:
        inputs["wasmCompiler"] = content_hash(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew")
        inputs["wasmStdlib"] = content_hash(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web")
        inputs["wasmHarness"] = sha(PACKAGE / "tests/wasm-check.mjs")
        inputs["browserRuntime"] = content_hash(ROOT / "packages/browser/vendor")
        inputs["browserMemory"] = sha(ROOT / "packages/browser/vendor/memory.js")
    return inputs


def build(content_dir: Path, output: Path, verify_wasm: bool = False) -> None:
    source_manifest_path = content_dir / "manifest.json"
    source_manifest_bytes = source_manifest_path.read_bytes()
    source_manifest = json.loads(source_manifest_bytes)
    documents = source_manifest["documents"]
    documents_by_path = {document["url"]: document for document in documents}
    rendered = []
    for route in source_manifest["routes"]:
        rendered_path = ROOT / route["htmlFile"]
        if sha(rendered_path) != route["htmlSha256"]:
            raise ValueError(f"rendered HTML hash mismatch: {route['path']}")
        document = documents_by_path.get(route["path"])
        if document is None:
            raise ValueError(f"missing Goose-exported search document: {route['path']}")
        if document["title"] != route["title"]:
            raise ValueError(f"search title mismatch: {route['path']}")
        rendered.append({"path": route["path"], "htmlSha256": route["htmlSha256"],
                         "sources": route["sourceProvenance"]})
    inputs = build_inputs(source_manifest_bytes, rendered, verify_wasm)
    cache_key = hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest()
    cache_path = output / "cache.json"
    if cache_path.is_file():
        try:
            cached = json.loads(cache_path.read_text())
            receipt_cached = cached["receipt"]
            published_manifest = output / "manifest.json"
            valid = cached["key"] == cache_key and cached.get("publishedManifestSha256") == sha(published_manifest) and artifact_ok(ROOT, receipt_cached["index"], receipt_cached["indexSha256"]) and artifact_ok(ROOT, receipt_cached["nativeQueryOutput"], receipt_cached["nativeQueryOutputSha256"]) and artifact_ok(ROOT, receipt_cached["nativeQueryBinary"], receipt_cached["nativeQueryBinarySha256"])
            if verify_wasm:
                valid = valid and receipt_cached.get("wasmVerificationStatus") == "passed" and artifact_ok(ROOT, receipt_cached["actualWasmQuery"]["wasm"], receipt_cached["actualWasmQuery"]["wasmSha256"])
            if valid:
                print(f"search index: cache hit ({len(documents)} public pages)")
                return
        except (KeyError, OSError, ValueError, json.JSONDecodeError):
            pass
    manifest = {"version": 1, "documents": documents}
    generated = output / "content-manifest.json"
    output.mkdir(parents=True, exist_ok=True)
    generated.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")
    builder = output / "search-build"
    bootstrap_goose(ROOT / "tools/search-build.goose", builder)
    index = output / "public.index"
    subprocess.run([str(builder), str(generated), str(index)], cwd=ROOT, check=True)
    native_source = PACKAGE / "tests/query.goose"
    native_query = output / "actual-query-native"
    bootstrap_goose(native_source, native_query, (PACKAGE / "src",))
    native_output = output / "actual-query.stdout"
    native_full_output = subprocess.check_output([str(native_query), str(index), "signal"], cwd=ROOT, text=True)
    native_count, native_rows = native_full_output.split("\n", 1)
    native_output.write_text(native_rows)
    receipt = {
        "format": "gandr-search-build-v1",
        "contentManifest": display_path(source_manifest_path),
        "contentManifestSha256": sha(source_manifest_path),
        "renderedPages": rendered,
        "index": display_path(index),
        "indexSha256": sha(index),
        "builderSource": "tools/search-build.goose",
        "builderSourceSha256": sha(ROOT / "tools/search-build.goose"),
        "queryPackage": "extensions/search/src/search.goose",
        "queryPackageSha256": sha(PACKAGE / "src/search.goose"),
        "nativeQueryOutput": display_path(native_output),
        "nativeQueryOutputSha256": sha(native_output),
        "nativeQueryBinary": display_path(native_query),
        "nativeQueryBinarySha256": sha(native_query),
        "cacheKey": cache_key,
    }
    if verify_wasm:
        full_index = index.read_text(encoding="utf-8")
        wasm_source = output / "actual-query.goose"
        wasm_source.write_text(
            'import search from '+json.dumps(str(PACKAGE/'src'))+';\n'
            f'const INDEX: const u8[:] = {json.dumps(full_index, ensure_ascii=False)};\n'
            'export fn query_count() -> i64 { var out:u8[>..]=[]; return search::query(INDEX,"signal",8,out); }\n'
            'export fn query_output() { var out:u8[>..]=[]; search::query(INDEX,"signal",8,out); print(out); }\n'
            'fn main() { }\n'
        )
        wasm = output / "actual-query.wasm"
        subprocess.run([str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"), str(wasm_source), "--stdlib", str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"), "-O2", "-o", str(wasm)], cwd=ROOT, check=True)
        subprocess.run(["node", str(PACKAGE / "tests/wasm-check.mjs"), str(wasm), native_count, str(native_output)], cwd=ROOT, check=True)
        receipt["wasmVerificationStatus"] = "passed"
        receipt["actualWasmQuery"] = {"source": display_path(wasm_source), "wasm": display_path(wasm), "nativeOutput": display_path(native_output), "needle": "signal", "fullExportedIndex": True, "expectedCount": int(native_count), "wasmSha256": sha(wasm)}
    else:
        receipt["wasmVerificationStatus"] = "not-run (optional --verify-wasm)"
    # Do not publish a successful cache marker if the content changed while
    # compilation was in progress.
    if sha(source_manifest_path) != inputs["contentManifest"]:
        raise RuntimeError("content manifest changed during search build")
    for page in rendered:
        rendered_path = ROOT / next(route["htmlFile"] for route in source_manifest["routes"] if route["path"] == page["path"])
        if sha(rendered_path) != page["htmlSha256"]:
            raise RuntimeError(f"rendered page changed during search build: {page['path']}")
    if build_inputs(source_manifest_path.read_bytes(), rendered, verify_wasm) != inputs:
        raise RuntimeError("declared search inputs changed during build")
    published_manifest = output / "manifest.json"
    published_manifest.write_text(json.dumps(receipt, indent=2) + "\n")
    cache_path.write_text(json.dumps({"version": 1, "key": cache_key, "inputs": inputs, "receipt": receipt, "publishedManifestSha256": sha(published_manifest)}, indent=2) + "\n")
    print(f"search index: indexed {len(documents)} public pages -> {index}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--content-dir", type=Path, default=ROOT / "build/search/content")
    parser.add_argument("--output", type=Path, default=OUT)
    parser.add_argument("--verify-wasm", action="store_true", help="compile and execute the full exported index in Wasm (requires Node)")
    args = parser.parse_args()
    build(args.content_dir, args.output, args.verify_wasm)
