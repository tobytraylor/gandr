#!/usr/bin/env bash
set -euo pipefail
# Installed examples live at SDK/examples; set GANDR_RELEASE_SDK in a checkout.
root_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
sdk="${GANDR_RELEASE_SDK:-$root_dir/..}"
sdk="$(CDPATH= cd -- "$sdk" && pwd)"
[[ -x "$sdk/bin/gsxc" ]] || { printf 'Set GANDR_RELEASE_SDK to an installed SDK directory.\n' >&2; exit 2; }
project="${1:-}"
case "$project" in sync-signals|async-loading|server-call|action) ;; *) printf 'usage: bash run.sh {sync-signals|async-loading|server-call|action} OUTPUT\n' >&2; exit 2;; esac
[[ $# == 2 ]] || { printf 'Supply a fresh output directory outside the SDK.\n' >&2; exit 2; }
out="$(realpath -m -- "$2")"
case "$out/" in "$root_dir/"*|"$sdk/"*) printf 'output must be outside source/SDK trees\n' >&2; exit 2;; esac
case "$root_dir/" in "$out/"*) printf 'output cannot contain the source tree\n' >&2; exit 2;; esac
case "$sdk/" in "$out/"*) printf 'output cannot contain the SDK\n' >&2; exit 2;; esac
[[ ! -e "$out" ]] || { printf 'output must be fresh; retain previous traces\n' >&2; exit 2; }
mkdir -p "$out"
cp -R "$root_dir/$project/." "$out/"
export GANDR_PROJECT_ROOT="$sdk/framework" GANDR_REPO_ROOT="$sdk/framework" GOOSE_HOME="$out/.goose-home"
mkdir -p "$GOOSE_HOME"
generated="$out/generated"
profile=()
case "$project" in
 async-loading) profile=(--async-view --functions "$out/Functions.gsx" --support "$out/capabilities.goose");;
 server-call) profile=(--async-view --functions "$out/Functions.gsx" --server-functions "$out/Server.gsx" --support "$out/capabilities.goose");;
 action) profile=(--actions --functions "$out/Functions.gsx" --server-functions "$out/Server.gsx" --support "$out/Backend.goose");;
esac
"$sdk/bin/gsxc" "$out/App.gsx" "${profile[@]}" --out "$generated"
{ printf 'import async_tasks from "%s/framework/packages/runtime/tasks";\n' "$sdk"; cat "$out/probe.goose.in"; } > "$generated/probe.goose"
"$sdk/toolchains/goose/goose" build --debug --stdlib "$sdk/toolchains/goose/stdlib" -o "$out/native-probe" "$generated/probe.goose"
"$out/native-probe" | tee "$out/native-output.txt"
"$sdk/toolchains/goosew/goosew" "$generated/probe.goose" --stdlib "$sdk/toolchains/goosew/stdlib-web" -O2 -o "$out/probe.wasm"
"$sdk/toolchains/goosew/goosew" "$generated/client.goose" --stdlib "$sdk/toolchains/goosew/stdlib-web" -O2 -o "$out/client.wasm"
printf 'PASS %s reference native assertions; O2 probe and client built\n' "$project"
