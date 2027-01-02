#!/usr/bin/env python3
"""Assemble the relocatable Linux-x64 Gandr developer-tool preview bundle.

This is contributor-side packaging orchestration.  The installed command is
the Goose-built `bin/gandr` plus a shell launcher; it does not invoke Python or
Node when a consumer runs it.
"""
from pathlib import Path
import hashlib
import argparse
import json
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build/tool-dist"


def copy(source: Path, target: Path) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    if source.is_dir():
        shutil.copytree(source, target, dirs_exist_ok=True)
    else:
        shutil.copy2(source, target)


def main() -> None:
    global OUT
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', type=Path, help='Contributor output directory; default build/tool-dist')
    parser.add_argument('--version', help='Explicit immutable SDK version; default is a content-derived development version')
    args = parser.parse_args()
    if args.output:
        candidate = args.output.resolve()
        if not candidate.is_relative_to(ROOT / "build") or candidate == ROOT / "build":
            raise SystemExit("tool distribution output must be a directory below build/")
        OUT = candidate
    if args.version and (not args.version[0].isdigit() or len(args.version)>96 or '..' in args.version or any(c not in 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-' for c in args.version)):
        raise SystemExit('invalid SDK version')
    if OUT.exists() and OUT.is_symlink():
        raise SystemExit("tool-dist must not be a symlink")
    if OUT.exists() and any(OUT.iterdir()):
        if args.output:
            raise SystemExit("explicit SDK output must be empty; retain prior candidates and choose a fresh directory")
        # Only the conventional, package-owned regenerable output may rebuild
        # in place. Explicit candidate/evidence paths are never removed.
        try:
            previous = json.loads((OUT / 'manifest.json').read_text())
        except (OSError, ValueError) as error:
            raise SystemExit('default tool-dist is not a recognized generated SDK') from error
        if previous.get('platform') != 'linux-x86_64' or previous.get('runtime') != 'goose-native-no-python-node':
            raise SystemExit('default tool-dist is not a recognized generated SDK')
    dependencies = json.loads((ROOT / "third_party/dependencies.json").read_text())["dependencies"]
    for dependency in dependencies:
        for name, expected in dependency["files"].items():
            source = ROOT / dependency["path"] / name
            if not source.is_file() or hashlib.sha256(source.read_bytes()).hexdigest() != expected:
                raise SystemExit(f"pinned dependency changed: {source}; review/update its pin and hashes before packaging")
    if OUT.exists():
        shutil.rmtree(OUT)
    OUT.mkdir(parents=True)

    # Generate the browser binding closure into build space before assembling
    # the bundle.  Ref-enabled GSX clients import these matched Goose modules
    # from the installed framework; keeping the generated files out of the
    # source tree prevents a stale or locally generated closure from becoming
    # an authoring input.
    binding_stage = ROOT / "build/tool-dist-binding-assets"
    if binding_stage.exists():
        shutil.rmtree(binding_stage)
    subprocess.run([
        str(ROOT / "scripts/gbind"),
        "--idl", str(ROOT / "bindings/idl/dom.idl"),
        "--idl", str(ROOT / "bindings/idl/fetch.idl"),
        "--idl", str(ROOT / "bindings/idl/html.idl"),
        "--select", str(ROOT / "bindings/refs.json"),
        "--out", str(binding_stage),
    ], cwd=ROOT, check=True)

    # Refresh each shipped command through its content-aware bootstrap before
    # copying, preventing a mixed newer-source/older-binary bundle.
    for launcher in (ROOT / "scripts/gandr", ROOT / "scripts/gsxc",
                     ROOT / "scripts/gsxfmt", ROOT / "scripts/gbind",
                     ROOT / "scripts/gsroutes", ROOT / "scripts/gsitebuild", ROOT / "scripts/gmodulecheck", ROOT / "scripts/gsdk"):
        subprocess.run([str(launcher), "--help"], cwd=ROOT, check=True,
                       stdout=subprocess.DEVNULL)

    files = [
        (ROOT / "build/module-check", "bin/module-check"),
        (ROOT / "build/gandr", "bin/gandr"),
        (ROOT / "build/sdk-manager", "bin/sdk-manager"),
        (ROOT / "packages/cli/sdk-shim.sh", "sdk-shim"),
        (ROOT / "packages/cli/sdk_manager.goose", "framework/packages/cli/sdk_manager.goose"),
        (ROOT / "packages/cli/sdk_manager.build", "framework/packages/cli/sdk_manager.build"),
        (ROOT / "packages/cli/sdk_exec.c", "framework/packages/cli/sdk_exec.c"),
        (ROOT / "packages/cli/sdk-shim.sh", "framework/packages/cli/sdk-shim.sh"),
        (ROOT / "build/gsxc", "bin/gsxc"),
        (ROOT / "build/compiler-guides/guide_data.goose", "framework/build/compiler-guides/guide_data.goose"),
        (ROOT / "build/compiler-guides/manifest.json", "docs/guide/manifest.json"),
        (ROOT / "build/gsxfmt", "bin/gsxfmt"),
        (ROOT / "build/gbind", "bin/gbind"),
        (ROOT / "build/gsroutes", "bin/gsroutes"),
        (ROOT / "build/site-build", "bin/site-build"),
        # The Goose-owned cache key records the framework compiler at its
        # conventional source-checkout path; retain that small compatibility
        # mirror while the public command uses bin/gsxc.
        (ROOT / "build/gsxc", "framework/build/gsxc"),
        (ROOT / ".tools/goose-v2026.6-linux-x64/goose", "toolchains/goose/goose"),
        (ROOT / ".tools/goose-v2026.6-linux-x64/stdlib", "toolchains/goose/stdlib"),
        (ROOT / ".tools/goose-v2026.6-linux-x64/tcclib", "toolchains/goose/tcclib"),
        (ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew", "toolchains/goosew/goosew"),
        (ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web", "toolchains/goosew/stdlib-web"),
        (ROOT / "packages/compiler", "framework/packages/compiler"),
        (ROOT / "bindings/browser.json", "framework/bindings/browser.json"),
        (ROOT / "bindings/refs.json", "framework/bindings/refs.json"),
        (ROOT / "bindings/idl", "framework/bindings/idl"),
        (ROOT / "bindings/runtime", "framework/bindings/runtime"),
        (binding_stage, "framework/bindings/generated"),
        (ROOT / "packages/formatting", "framework/packages/formatting"),
        (ROOT / "packages/highlight", "framework/packages/highlight"),
        (ROOT / "packages/routing", "framework/packages/routing"),
        (ROOT / "packages/runtime", "framework/packages/runtime"),
        (ROOT / "packages/cli/third_party", "framework/packages/cli/third_party"),
        (ROOT / "packages/cli/build_hash", "framework/packages/cli/build_hash"),
        (ROOT / "packages/cli/output", "framework/packages/cli/output"),
        (ROOT / "third_party", "framework/third_party"),
        (ROOT / "packages/server/development", "framework/packages/server/development"),
        (ROOT / "packages/browser/dev-watch.js", "framework/packages/browser/dev-watch.js"),
        (ROOT / "packages/server/application.goose", "framework/packages/server/application.goose"),
        (ROOT / "packages/server/application_workers.goose", "framework/packages/server/application_workers.goose"),
        (ROOT / "packages/server/transport.c", "framework/packages/server/transport.c"),
        (ROOT / "packages/server/application.build", "framework/packages/server/application.build"),
        (ROOT / "packages/server/native", "framework/packages/server/native"),
        (ROOT / "packages/server/native-files.txt", "framework/packages/server/native-files.txt"),
        (ROOT / "packages/server/third_party", "framework/packages/server/third_party"),
        (ROOT / "packages/server/gzip_module.goose", "framework/packages/server/gzip_module.goose"),
        (ROOT / "packages/server/site_application.goose", "framework/packages/server/site_application.goose"),
        (ROOT / "packages/server/site_application.build", "framework/packages/server/site_application.build"),
        (ROOT / "packages/browser/solid-bridge.js", "framework/packages/browser/solid-bridge.js"),
        (ROOT / "packages/browser/task-bridge.js", "framework/packages/browser/task-bridge.js"),
        (ROOT / "packages/browser/stream-clock.js", "framework/packages/browser/stream-clock.js"),
        (ROOT / "packages/browser/dev-css.js", "framework/packages/browser/dev-css.js"),
        (ROOT / "packages/browser/dev-reload.js", "framework/packages/browser/dev-reload.js"),
        (ROOT / "packages/browser/vendor", "framework/packages/browser/vendor"),
        # Stable compiler repair guides are referenced by JSON diagnostics via
        # paths relative to the installed framework root.
        (ROOT / "docs/diagnostics", "framework/docs/diagnostics"),
        (ROOT / "docs/sdk", "docs"),
        (ROOT / "packages/cli/sdk-agent-instructions.md", "AGENTS.md"),
        (ROOT / "docs/guide/goose-gandr-authoring", "skills/goose-gandr-authoring"),
        (ROOT / "SECURITY.md", "SECURITY.md"),
        (ROOT / "build/config/ports.goose", "framework/build/config/ports.goose"),
        (ROOT / "scripts/goose", "framework/scripts/goose"),
        (ROOT / "packages/cli/scaffolding.goose", "framework/packages/cli/scaffolding.goose"),
        (ROOT / "packages/cli/example_projects.goose", "framework/packages/cli/example_projects.goose"),
        (ROOT / "packages/cli/scaffold_questions.goose", "framework/packages/cli/scaffold_questions.goose"),
        (ROOT / "packages/cli/notifications.goose", "framework/packages/cli/notifications.goose"),
        (ROOT / "extensions/prompts", "framework/extensions/prompts"),
        (ROOT / "packages/cli/gandr.goose", "framework/packages/cli/gandr.goose"),
        (ROOT / "packages/cli/gandr_exec.c", "framework/packages/cli/gandr_exec.c"),
        (ROOT / "packages/cli/gandr.build", "framework/packages/cli/gandr.build"),
        (ROOT / "tools/routes.goose", "framework/tools/routes.goose"),
        (ROOT / "tools/module_check.goose", "framework/tools/module_check.goose"),
        (ROOT / "tools/site_build.goose", "framework/tools/site_build.goose"),
        (ROOT / "tools/site_build.build", "framework/tools/site_build.build"),
        (ROOT / "scripts/gsroutes", "framework/scripts/gsroutes"),
        (ROOT / "templates", "templates"),
        (ROOT / "LICENSE", "licenses/gandr/LICENSE"),
        (ROOT / "NOTICE", "licenses/gandr/NOTICE"),
        (ROOT / ".tools/goose-v2026.6-linux-x64/LICENSE", "licenses/goose/LICENSE"),
        (ROOT / ".tools/goose-v2026.6-linux-x64/licenses/tinycc/COPYING", "licenses/tinycc/COPYING"),
        (ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/LICENSE", "licenses/goose-to-wasm/LICENSE"),
        (ROOT / "packages/browser/vendor/LICENSE", "licenses/browser-vendor/LICENSE"),
    ]
    prepared_guides=json.loads((ROOT/'build/compiler-guides/manifest.json').read_text())
    for topic in prepared_guides['topics']:
        files.append((ROOT/'build/compiler-guides/cards'/(topic['id']+'.md'), 'docs/guide/'+topic['id']+'.md'))
    for source, relative in files:
        if not source.exists():
            raise SystemExit(f"missing bundle input: {source}")
        copy(source, OUT / relative)

    # The linked provider is authoritative. Check that the readable card output
    # and build metadata are from the exact compiler being packaged.
    guide_metadata = json.loads(subprocess.check_output(
        [str(OUT/'bin/gsxc'), '--guide', 'list', '--json'], cwd=OUT))
    guide_manifest = json.loads((OUT/'docs/guide/manifest.json').read_text())
    for field in ('compilerBuildId', 'guideSetHash'):
        if guide_metadata[field] != guide_manifest[field]:
            raise SystemExit('compiler guide metadata differs from linked provider: '+field)
    if guide_metadata['topics'] != [
        {key:row[key] for key in ('id','title','summary','profiles','bytes','sha256')}
        for row in guide_manifest['topics']
    ]:
        raise SystemExit('compiler guide topics differ from prepared cards')

    launcher = OUT / "gandr"
    launcher.write_text("""#!/usr/bin/env bash
set -euo pipefail
bundle_dir=\"$(CDPATH= cd -- \"$(dirname -- \"${BASH_SOURCE[0]}\")\" && pwd)\"
if [[ \"${1:-}\" == guide ]]; then exec \"$bundle_dir/bin/gsxc\" --guide \"${@:2}\"; fi
IFS= read -r GANDR_SDK_VERSION < \"$bundle_dir/VERSION\"
export GANDR_SDK_VERSION
export GANDR_REPO_ROOT=\"$bundle_dir/framework\"
export GANDR_BROWSER_BINDINGS=\"$bundle_dir/framework/bindings/generated\"
export GANDR_GSXC=\"$bundle_dir/bin/gsxc\"
export GANDR_GSROUTES=\"$bundle_dir/bin/gsroutes\"
export GANDR_MODULE_CHECK="$bundle_dir/bin/module-check"
export GANDR_SITE_BUILD=\"$bundle_dir/bin/site-build\"
export GANDR_GOOSE=\"$bundle_dir/toolchains/goose/goose\"
export GANDR_WASM=\"$bundle_dir/toolchains/goosew/goosew\"
export GANDR_NATIVE_STDLIB=\"$bundle_dir/toolchains/goose/stdlib\"
export GANDR_WASM_STDLIB=\"$bundle_dir/toolchains/goosew/stdlib-web\"
export GANDR_TEMPLATE_ROOT=\"$bundle_dir/templates\"
export GANDR_CC=\"${GOOSE_CC:-$(command -v gcc || command -v clang || command -v cc || true)}\"
export GANDR_DOCTOR_OS=\"$(uname -s 2>/dev/null || printf unknown)\"
export GANDR_DOCTOR_ARCH=\"$(uname -m 2>/dev/null || printf unknown)\"
export GANDR_DOCTOR_PLATFORM=\"$GANDR_DOCTOR_OS $GANDR_DOCTOR_ARCH\"
export GANDR_DOCTOR_GOOSE=\"$(\"$GANDR_GOOSE\" --version 2>&1 || printf 'failed to execute bundled Goose')\"
export GANDR_DOCTOR_WASM=\"$(\"$GANDR_WASM\" --version 2>&1 || printf 'failed to execute bundled Goose Wasm compiler')\"
export GANDR_DOCTOR_CC=\"${GANDR_CC:-missing}\"
export GANDR_DOCTOR_PKG_CONFIG=\"$(command -v pkg-config 2>/dev/null || printf missing)\"
export GANDR_DOCTOR_LIBUV=\"missing\"
if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists libuv; then export GANDR_DOCTOR_LIBUV=\"$(pkg-config --modversion libuv 2>/dev/null || printf installed)\"; fi
export GANDR_DOCTOR_PYTHON=\"not required by installed consumer bundle\"
export GANDR_DOCTOR_NODE=\"not required by installed consumer bundle\"
export GANDR_DOCTOR_GOOSE_EXPECTED=\"v2026.6\"
export GANDR_DOCTOR_WASM_EXPECTED=\"v2026.6-10\"
command=\"${1:-}\"
if [[ \"$command\" == site-build || \"$command\" == gsroutes ]]; then
  exec \"$bundle_dir/bin/$command\" \"${@:2}\"
fi
# Parse once in Goose, retaining spaces and newlines without shell evaluation.
cli_args=\"$(mktemp)\"
if \"$bundle_dir/bin/gandr\" --parse-cli \"$@\" > \"$cli_args\"; then
    mapfile -d '' -t normalized_args < \"$cli_args\"
    rm -f -- \"$cli_args\"
else
    cli_status=$?; rm -f -- \"$cli_args\"; exit \"$cli_status\"
fi
set -- \"${normalized_args[@]}\"
command=\"${1:-}\"
if [[ \"$command\" == lsp ]]; then exec \"$bundle_dir/bin/gsxc\" --lsp \"${@:2}\"; fi
if [[ \"$command\" == new-from ]]; then
  [[ $# == 3 ]] || { printf 'gandr: usage: gandr new PATH --from EXAMPLE_DIR\\n' >&2; exit 2; }
  target=\"$2\"; source_dir=\"$3\"
  if [[ \"$target\" != /* ]]; then target=\"$PWD/$target\"; fi
  if [[ \"$source_dir\" != /* ]]; then source_dir=\"$PWD/$source_dir\"; fi
  export GANDR_NEW_PATH=\"$target\" GANDR_NEW_SOURCE=\"$source_dir\"
  exec \"$bundle_dir/bin/gandr\" new-from
fi
if [[ \"$command\" == new ]]; then
  [[ $# == 2 || $# == 3 || $# == 4 || ( $# == 5 && \"$5\" == interactive ) ]] || { printf 'gandr: usage: gandr new [PATH] [--interactive] [--template NAME] [--with ui]\\n' >&2; exit 2; }
  target=\"$2\"; if [[ -n \"$target\" && \"$target\" != /* ]]; then target=\"$PWD/$target\"; fi
  export GANDR_NEW_PATH=\"$target\" GANDR_NEW_CWD=\"$PWD\" GANDR_NEW_TEMPLATE=\"${3-minimal}\"
  unset GANDR_NEW_WITH GANDR_NEW_INTERACTIVE
  if [[ -n \"${4:-}\" ]]; then export GANDR_NEW_WITH=\"$4\"; fi
  if [[ $# == 5 ]]; then export GANDR_NEW_INTERACTIVE=1; fi
  \"$bundle_dir/bin/gandr\" new
  exit 0
fi
  if [[ \"$command\" == check || \"$command\" == plan || \"$command\" == build || \"$command\" == dev || \"$command\" == export ]]; then
  unset GANDR_CHECK_DIAGNOSTICS
  if [[ \"$command\" == check && $# == 4 && \"$3\" == --diagnostics ]]; then export GANDR_CHECK_DIAGNOSTICS=\"$4\"; set -- \"$1\" \"$2\"; fi
  unset GANDR_WATCH
  if [[ \"$command\" == dev && $# == 3 && \"$3\" == --watch ]]; then export GANDR_WATCH=1; set -- \"$1\" \"$2\"; fi
  [[ $# == 2 ]] || { printf 'gandr: usage: gandr %s [PATH]\\n' \"$command\" >&2; exit 2; }
  project=\"$2\"; if [[ \"$project\" != /* ]]; then project=\"$PWD/$project\"; fi
  [[ -d \"$project\" ]] || { printf 'gandr: project directory does not exist: %s\\n' \"$project\" >&2; exit 1; }
  project=\"$(cd -- \"$project\" && pwd -P)\"
  export GANDR_PROJECT_ROOT=\"$project\"
  export GANDR_DEV_CSS=\"$project/app.css\"
  if [[ \"$command\" == dev && ( -f \"$project/app.css\" || \"${GANDR_DEV_STATE:-}\" == 1 || \"${GANDR_WATCH:-}\" == 1 ) ]]; then export GANDR_DEV_MODE=1; else unset GANDR_DEV_MODE; fi
  export GOOSE_HOME=\"$project/build/gandr/goose-home\"
  if [[ \"$command\" == check || \"$command\" == plan ]]; then
    (cd \"$project\" && \"$bundle_dir/bin/gandr\" \"$command\")
    exit 0
  fi
  if [[ \"$command\" == export ]]; then
    (cd \"$project\" && \"$bundle_dir/bin/gandr\" export-goose)
    exit 0
  fi
  if [[ \"$command\" == dev && \"${GANDR_WATCH:-}\" == 1 ]]; then
    export GANDR_COORDINATOR_TOOL=\"$bundle_dir/bin/gandr\"
    cd \"$project\" && exec \"$bundle_dir/bin/gandr\" dev-coordinator
  fi
  \"$bundle_dir/bin/gandr\" build-goose
  if [[ \"$command\" == dev ]]; then
    if [[ \"${GANDR_DEV_STATE:-}\" == 1 || \"${GANDR_WATCH:-}\" == 1 ]]; then
      export GANDR_COORDINATOR_TOOL=\"$bundle_dir/bin/gandr\"
      cd \"$project\" && exec \"$bundle_dir/bin/gandr\" dev-coordinator
    fi
    cd \"$project/build/gandr\" && exec ./native 5590
  fi
  exit 0
fi
exec \"$bundle_dir/bin/gandr\" \"$@\"
""")
    launcher.chmod(0o755)
    for path in (OUT / "bin").iterdir():
        path.chmod(path.stat().st_mode | 0o111)
    (OUT/'sdk-shim').chmod(0o755)
    identity = hashlib.sha256()
    for path in sorted(p for p in OUT.rglob('*') if p.is_file()):
        identity.update(str(path.relative_to(OUT)).encode()); identity.update(b'\0')
        identity.update(hashlib.sha256(path.read_bytes()).digest())
    version = args.version or '0.1.0-dev.' + identity.hexdigest()[:12]
    (OUT/'VERSION').write_text(version+'\n')
    manifest = {
        "format": 1,
        "platform": "linux-x86_64",
        "runtime": "goose-native-no-python-node",
        "embeddedGuides": {
            "schemaVersion": guide_metadata['schemaVersion'],
            "compilerBuildId": guide_metadata['compilerBuildId'],
            "guideSetHash": guide_metadata['guideSetHash'],
            "provider": "bin/gsxc",
            "providerSha256": hashlib.sha256((OUT/'bin/gsxc').read_bytes()).hexdigest(),
        },
        "components": {
            "gandr": {"version": version, "license": "licenses/gandr/LICENSE"},
            "goose": {"version": "v2026.6", "license": "licenses/goose/LICENSE"},
            "goose-to-wasm": {"version": "v2026.6-10", "license": "licenses/goose-to-wasm/LICENSE"},
            "tinycc": {"version": "bundled-with-goose-v2026.6", "license": "licenses/tinycc/COPYING"},
            "browser-vendor": {"version": "see licenses/browser-vendor/LICENSE", "license": "licenses/browser-vendor/LICENSE"},
        },
        "files": {},
    }
    for dependency in dependencies:
        license_file = "LICENSE" if "LICENSE" in dependency["files"] else "LICENSE-APACHE"
        if license_file not in dependency["files"]:
            raise SystemExit(f"missing pinned license file: {dependency['name']}")
        manifest["components"][dependency["name"]] = {
            "version": dependency["commit"], "repository": dependency["repository"],
            "license": "framework/" + dependency["path"] + "/" + license_file,
            "source": "framework/" + dependency["path"],
        }
    for path in sorted(p for p in OUT.rglob("*") if p.is_file() and p != OUT / "manifest.json"):
        manifest["files"][str(path.relative_to(OUT))] = {"bytes": path.stat().st_size, "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"Gandr tool bundle: {OUT} ({len(manifest['files'])} files)")


if __name__ == "__main__":
    main()
