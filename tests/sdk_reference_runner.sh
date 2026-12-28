#!/usr/bin/env bash
set -euo pipefail
sdk="$(cd -- "$1" && pwd)"
source="$(cd -- "$2" && pwd)"
project="$3"
out="$4"
case "$project" in sync-signals|async-loading|server-call|action) ;; *) exit 2;; esac
[[ ! -e "$out" ]] || { printf 'Choose a fresh output directory\n' >&2; exit 2; }
mkdir -p "$out"
cp -R "$source/$project/." "$out/"
export GANDR_PROJECT_ROOT="$sdk/framework" GANDR_REPO_ROOT="$sdk/framework" GOOSE_HOME="$out/.goose-home"
mkdir -p "$GOOSE_HOME"
cd "$out"
mapfile -d '' -t arguments < arguments
"$sdk/bin/gsxc" "${arguments[@]}" --namespace solid_model --out "$out/generated"
{ printf 'import async_tasks from "%s/framework/packages/runtime/tasks";\n' "$sdk"; cat probe.goose.in; } > generated/probe.goose
"$sdk/toolchains/goose/goose" build --debug --stdlib "$sdk/toolchains/goose/stdlib" -o "$out/native-probe" generated/probe.goose
"$out/native-probe" | tee native-output.txt
"$sdk/toolchains/goosew/goosew" generated/probe.goose --stdlib "$sdk/toolchains/goosew/stdlib-web" -O2 --wasm-max-pages 256 -o probe.wasm
"$sdk/toolchains/goosew/goosew" generated/client.goose --stdlib "$sdk/toolchains/goosew/stdlib-web" -O2 --wasm-max-pages 256 -o client.wasm
