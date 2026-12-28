#!/usr/bin/env python3
"""Build the three collision-free canonical package previews for the site host."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import shutil

from gandr_build_cache import run_cached_stage

ROOT = Path(__file__).resolve().parents[1]
OUT_DEFAULT = ROOT / "build/isolated-previews"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(args: list[Path | str], cwd: Path, env: dict[str, str], log: Path) -> None:
    with log.open("ab") as stream:
        subprocess.run([str(item) for item in args], cwd=cwd, env=env, check=True, stdout=stream, stderr=subprocess.STDOUT)


def fixture(slug: str, model: str, package_import: str, package_alias: str) -> str:
    if slug == "i18n":
        body_checks = 'assert(find(body,"Hello, Ada!")>=0); assert(find(body,"2 messages")>=0);'
        mutation = 'assert(model::apply(state,1)!=0); assert(app::valid(state)); assert(model::apply(state,2)!=0); assert(app::valid(state));'
        after = 'assert(find(body,"¡Hola, Ada!")>=0); assert(find(body,"Exactamente un mensaje")>=0);'
    elif slug == "enum-callback":
        body_checks = 'assert(find(body,"Hello, Ada!")>=0);'
        mutation = 'assert(model::apply(state,0)!=0); assert(app::valid(state));'
        after = 'assert(find(body,"¡Hola, Ada!")>=0); assert(model::apply(state,1)!=0); assert(app::valid(state)); body.clear(); model::html(body,state); assert(find(body,"Hello, Ada!")>=0);'
    else:
        body_checks = 'assert(find(body,">3</span>")>=0);'
        mutation = 'assert(model::apply(state,0)!=0); assert(app::valid(state));'
        after = 'assert(find(body,">7</span>")>=0); assert(model::apply(state,1)!=0); assert(app::valid(state)); body.clear(); model::html(body,state); assert(find(body,">1</span>")>=0);'
    return f'''import std;
import os;
import {model};
import {package_alias} from "{package_import}";
namespace app={model};
fn main() {{
    var state=app::initial(); var body:u8[>..]=[];
    assert(app::valid(state)); app::html(body,state); {body_checks}
    assert(write_file_atomic("../body.html",body)); var image:app::State[1]=[state];
    assert(write_file("../state.bin",to_bytes(image)));
    {mutation.replace('model::', 'app::')} body.clear(); app::html(body,state); {after.replace('model::', 'app::')}
    print("PASS isolated {slug} initial and mutation trace");
}}
'''


CASES = [
    {"slug": "i18n", "url": "/demos/i18n", "source": ROOT / "examples/i18n_gsx/Component.gsx", "packages": [ROOT / "build/packages/i18n"], "package_alias": "messages"},
    {"slug": "enum-callback", "url": "/demos/enum-callback", "source": ROOT / "examples/components/EnumCallback.gsx", "packages": [ROOT / "build/packages/i18n"], "package_alias": "messages"},
    {"slug": "record-text-arguments", "url": "/demos/record-text-arguments", "source": ROOT / "examples/modules/record-text-args/App.gsx", "packages": [ROOT / "examples/modules/record-text-args/helpers"], "package_alias": "people"},
]


def package_file(path: Path) -> Path:
    for name in ("messages.goose", "people.goose"):
        candidate = path / name
        if candidate.is_file():
            return candidate
    candidates = sorted(path.glob("*.goose"))
    if len(candidates) == 1:
        return candidates[0]
    raise SystemExit(f"cannot identify canonical package file in {path}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--sdk", type=Path, required=True)
    parser.add_argument("--output", type=Path, default=OUT_DEFAULT)
    parser.add_argument("--rebuild", action="store_true", help="Ignore valid preview cache entries")
    args = parser.parse_args()
    sdk = args.sdk.resolve()
    out = args.output if args.output.is_absolute() else ROOT / args.output
    out.mkdir(parents=True, exist_ok=True)
    source_files = [case["source"] for case in CASES] + [package_file(path) for case in CASES for path in case["packages"]]
    before = {str(path): digest(path) for path in source_files}
    for case in CASES:
        if not case["source"].is_file() or any(not path.is_file() and not path.is_dir() for path in case["packages"]):
            raise SystemExit(f"missing canonical source/package for {case['slug']}")
    framework = sdk / "framework"
    env = os.environ.copy()
    env.update({"GANDR_PROJECT_ROOT": str(framework), "GANDR_REPO_ROOT": str(framework),
                "GANDR_GOOSE": str(sdk / "toolchains/goose/goose"), "GANDR_WASM": str(sdk / "toolchains/goosew/goosew"),
                "GANDR_NATIVE_STDLIB": str(sdk / "toolchains/goose/stdlib"), "GANDR_WASM_STDLIB": str(sdk / "toolchains/goosew/stdlib-web"),
                "GOOSE_HOME": str(out / "goose-home")})
    (out / "goose-home").mkdir(exist_ok=True)
    previews = []
    for case in CASES:
        slug = case["slug"]
        case_out = out / slug
        generated = case_out / "generated"
        generated.mkdir(parents=True, exist_ok=True)
        def build_case():
            namespace = slug.replace("-", "_") + "_model"
            run([sdk / "bin/gsxc", case["source"], "--out", generated, "--namespace", namespace], ROOT, env, case_out / "build.log")
            package_import = os.path.relpath(case["packages"][0], generated)
            fixture_file = generated / "initial-proof.goose"
            fixture_file.write_text(fixture(slug, namespace, package_import, case["package_alias"]), encoding="utf-8")
            native = generated / "native-proof"
            run([sdk / "toolchains/goose/goose", "build", "--debug", "--stdlib", sdk / "toolchains/goose/stdlib", "-o", native, fixture_file], generated, env, case_out / "build.log")
            native_log = case_out / "native-output.log"
            with native_log.open("wb") as stream:
                subprocess.run([str(native)], cwd=generated, env=env, check=True, stdout=stream, stderr=subprocess.STDOUT)
            wasm = case_out / "client.wasm"
            run([sdk / "toolchains/goosew/goosew", generated / "client.goose", "--stdlib", sdk / "toolchains/goosew/stdlib-web", "-O2", "--wasm-max-pages", "256", "-o", wasm], ROOT, env, case_out / "build.log")
        cc = shutil.which(env.get("GOOSE_CC") or env.get("CC") or "cc")
        result = run_cached_stage(
            "isolated-" + slug,
            inputs=[Path(__file__), sdk, case["source"], *case["packages"],
                    *([Path(cc).resolve()] if cc else [])],
            outputs=[], output_dirs=[case_out], root=ROOT,
            cache_dir=out / "cache", force=args.rebuild,
            context={"sdk": str(sdk), "output": str(case_out),
                     "environment": {key: env.get(key, "") for key in (
                         "CC", "GOOSE_CC", "CFLAGS", "LDFLAGS", "PATH", "CPATH", "LIBRARY_PATH",
                         "C_INCLUDE_PATH", "LD_LIBRARY_PATH", "GANDR_COMPILER_MODE")},
                     "sdkExecutableModes": {str(path.relative_to(sdk)): path.stat().st_mode & 0o111
                                             for path in sorted(sdk.rglob("*")) if path.is_file()}},
            run=build_case)
        print("Isolated preview", slug + ":", result.status, "(" + result.reason + ")")
        wasm = case_out / "client.wasm"
        manifest = json.loads((generated / "manifest.json").read_text(encoding="utf-8"))
        assets = {}
        for key, path in (("body", case_out / "body.html"), ("state", case_out / "state.bin"), ("wasm", wasm)):
            assets[key] = {"file": str(path.relative_to(ROOT)), "bytes": path.stat().st_size, "sha256": digest(path)}
        previews.append({"slug": slug, "url": case["url"], "schema": manifest["schema"],
                        "sources": [{"path": str(case["source"].relative_to(ROOT)), "sha256": digest(case["source"])}] +
                                   [{"path": str(path.relative_to(ROOT)), "sha256": digest(path)} for path in [package_file(path) for path in case["packages"]]],
                        "assets": assets})
    after = {str(path): digest(path) for path in source_files}
    if before != after:
        raise SystemExit("canonical source changed during isolated preview build")
    version_file = sdk / "VERSION"
    if not version_file.is_file():
        raise SystemExit(f"SDK VERSION is missing: {version_file}")
    manifest = {"format": 1, "sdkVersion": version_file.read_text(encoding="utf-8").strip(), "previews": previews}
    manifest_path = out / "manifest.json"
    manifest_text = json.dumps(manifest, indent=2) + "\n"
    if not manifest_path.is_file() or manifest_path.read_text() != manifest_text:
        manifest_path.write_text(manifest_text, encoding="utf-8")
    print(json.dumps({"previews": len(previews), "output": str(out), "manifestSha256": digest(out / "manifest.json")}, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
