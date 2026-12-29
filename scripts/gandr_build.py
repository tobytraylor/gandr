#!/usr/bin/env python3
"""Build one Gandr project with independent content-addressed stages."""
from __future__ import annotations
import argparse, json, os, shutil, subprocess
from pathlib import Path
from gandr_build_cache import run_cached_stage

def write_changed(path: Path, data: bytes) -> None:
    if path.is_file() and path.read_bytes() == data: return
    path.parent.mkdir(parents=True, exist_ok=True); path.write_bytes(data)

def native_files(repo: Path) -> list[Path]:
    manifest = repo / "packages/server/native-files.txt"
    if not manifest.is_file():
        raise ValueError(f"gandr build: missing native file manifest: {manifest}")
    entries: list[Path] = []
    for raw in manifest.read_text().splitlines():
        relative = raw.strip()
        if not relative or relative.startswith("#"):
            continue
        path = Path(relative)
        if path.is_absolute() or "\\" in relative or any(part in ("", ".", "..") for part in path.parts):
            raise ValueError(f"gandr build: unsafe native file manifest entry: {relative}")
        source = repo / path
        if not source.is_file() or source.is_symlink():
            raise ValueError(f"gandr build: missing or linked native file: {relative}")
        entries.append(path)
    return entries

def stage_native_files(repo: Path, framework: Path, entries: list[Path]) -> None:
    manifest = repo / "packages/server/native-files.txt"
    write_changed(framework / "native-files.txt", manifest.read_bytes())
    for relative in entries:
        write_changed(framework / relative.relative_to("packages/server"), (repo / relative).read_bytes())

def main() -> int:
    p = argparse.ArgumentParser(); p.add_argument("project", type=Path); p.add_argument("--repo", type=Path, required=True)
    a = p.parse_args(); project, repo = a.project.resolve(), a.repo.resolve()
    build_root = project / "build"
    # Generated directories are owned by this build; never follow a previous
    # output symlink while staging files or publishing cache metadata.
    if build_root.is_symlink() or (build_root.exists() and any(path.is_symlink() for path in build_root.rglob("*"))):
        raise ValueError("gandr build: generated build directory must not contain symlinks")
    out = build_root / "gandr"; generated = out / "generated"; framework = out / "framework"
    generated.mkdir(parents=True, exist_ok=True); framework.mkdir(parents=True, exist_ok=True)
    native_manifest_entries = native_files(repo)
    stage_native_files(repo, framework, native_manifest_entries)
    config = framework / "config"; config.mkdir(parents=True, exist_ok=True)
    host = framework / "application.goose"; write_changed(host, (repo / "packages/server/application.goose").read_text().replace('import app_model;', 'import app_model from "../generated";').replace('import ports;', 'import ports from "./config";').encode())
    write_changed(framework / "transport.c", (repo / "packages/server/transport.c").read_bytes()); write_changed(framework / "application.build", (repo / "packages/server/application.build").read_bytes()); write_changed(config / "ports.goose", (repo / "build/config/ports.goose").read_bytes())
    browser = framework / "browser"; vendor = browser / "vendor"; vendor.mkdir(parents=True, exist_ok=True); write_changed(browser / "solid-bridge.js", (repo / "packages/browser/solid-bridge.js").read_bytes())
    for name in ("runtime.js", "memory.js", "float.js", "math.js", "LICENSE"): write_changed(vendor / name, (repo / "packages/browser/vendor" / name).read_bytes())
    write_changed(framework / "LICENSE", (repo / "LICENSE").read_bytes())
    goose = repo / ".tools/goose-v2026.6-linux-x64/goose"; wasm = repo / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"; wasm_std = repo / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"
    native_std = repo / ".tools/goose-v2026.6-linux-x64/stdlib"
    if not goose.is_file() or not native_std.is_dir():
        raise ValueError("gandr build: pinned native Goose compiler and standard library are required")
    # Resolve/bootstrap the actual compiler before deciding whether lowering
    # can be reused. A changed executable is an input even with identical GSX.
    subprocess.run([str(repo / "scripts/gsxc"), "--help"], check=True, stdout=subprocess.DEVNULL)
    cc_name = os.environ.get("GOOSE_CC") or "gcc"; cc = Path(shutil.which(cc_name) or cc_name)
    model, client, manifest, wasm_out = (generated / n for n in ("app_model.goose", "client.goose", "manifest.json", "app.wasm"))
    def gsx(): subprocess.run([str(repo / "scripts/gsxc"), str(project / "src/App.gsx"), "--out", str(generated), "--namespace", "app_model"], check=True)
    r_gsx = run_cached_stage("gsx", inputs=[project / "src/App.gsx", repo / "packages/compiler", repo / "packages/formatting", repo / "packages/runtime/tasks/owned_text.goose", repo / "scripts/gsxc", repo / "scripts/goose", repo / "build/gsxc", goose, native_std], outputs=[client, model, manifest], context={"profile":"resumable"}, run=gsx, root=project)
    def wasm_build(): subprocess.run([str(wasm), str(client), "--stdlib", str(wasm_std), "-O2", "--wasm-max-pages", "256", "-o", str(wasm_out)], check=True)
    r_wasm = run_cached_stage("wasm", inputs=[client, model, manifest, wasm, wasm_std], outputs=[wasm_out], context={"profile":"resumable", "flags":"O2/pages256"}, run=wasm_build, root=project)
    native = out / "native"
    gzip_module = out / "gandr-gzip.so"
    def gzip_build():
        candidate = gzip_module.with_suffix('.so.candidate')
        subprocess.run([str(goose), 'build', '--debug', '--shared', '--stdlib', str(native_std), '--cc', str(cc), '-o', str(candidate), str(framework / 'gzip_module.goose')], check=True)
        candidate.replace(gzip_module)
    r_gzip = run_cached_stage('gzip', inputs=[framework / 'gzip_module.goose', framework / 'third_party/goose_compress', goose, native_std, cc], outputs=[gzip_module], context={'flags':'debug/shared', **{name:os.environ.get(name,'') for name in ('CFLAGS','LDFLAGS','CPATH','C_INCLUDE_PATH','LIBRARY_PATH','LD_LIBRARY_PATH')}}, run=gzip_build, root=project)
    def native_build(): subprocess.run([str(repo / "scripts/goose"), "build", "--debug", "--stdlib", str(native_std), "--cc", str(cc), "-o", str(native), str(host)], check=True)
    native_inputs = [host, framework / "application.build", framework / "transport.c", config / "ports.goose", model, repo / "packages/server/native-files.txt", *[repo / path for path in native_manifest_entries], repo / ".tools/goose-v2026.6-linux-x64/stdlib", goose, cc]
    env_context = {name: os.environ.get(name, "") for name in ("CPATH", "C_INCLUDE_PATH", "LIBRARY_PATH", "LD_LIBRARY_PATH", "GOOSE_CC", "CFLAGS", "LDFLAGS")}
    for name in ("CPATH", "C_INCLUDE_PATH", "LIBRARY_PATH", "LD_LIBRARY_PATH"):
        for item in os.environ.get(name, "").split(os.pathsep):
            if item: native_inputs.append(Path(item))
    r_native = run_cached_stage("native-host", inputs=native_inputs + [repo / "scripts/goose", repo / "scripts/gandr_build.py"], outputs=[native], context={"profile":"resumable", "cc":str(cc), **env_context}, run=native_build, root=project)
    source_copy, bridge_copy, wasm_copy, css_copy = out / "App.gsx", out / "application-bridge.js", out / "app.wasm", out / "app.css"; vendor_out = out / "vendor"; vendor_out.mkdir(exist_ok=True); vendor_outputs = [vendor_out / n for n in ("runtime.js", "memory.js", "float.js", "math.js", "LICENSE")]
    def assets():
        shutil.copyfile(project / "src/App.gsx", source_copy); shutil.copyfile(browser / "solid-bridge.js", bridge_copy); shutil.copyfile(wasm_out, wasm_copy)
        css = project / "app.css"; shutil.copyfile(css, css_copy) if css.exists() else css_copy.write_bytes(b"")
        for name, dest in zip(("runtime.js", "memory.js", "float.js", "math.js", "LICENSE"), vendor_outputs): shutil.copyfile(vendor / name, dest)
    css_input = project / "app.css"; asset_inputs = [project / "src/App.gsx", browser / "solid-bridge.js", *[vendor / n for n in ("runtime.js", "memory.js", "float.js", "math.js", "LICENSE")], wasm_out]
    if css_input.exists(): asset_inputs.append(css_input)
    r_assets = run_cached_stage("assets", inputs=asset_inputs, outputs=[source_copy, bridge_copy, wasm_copy, css_copy, *vendor_outputs], context={"profile":"resumable", "has_css":css_input.exists()}, run=assets, root=project)
    report = {"profile":"resumable", "stages":[r.report() for r in (r_gsx, r_wasm, r_gzip, r_native, r_assets)]}; (out / "build-report.json").write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    for r in (r_gsx, r_wasm, r_gzip, r_native, r_assets): print(f"{r.stage}: {r.status}")
if __name__ == "__main__": raise SystemExit(main())
