#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
if [[ -z "${GANDR_SDK:-}" && -n "${GANDR_HOME:-}" ]]; then
    IFS= read -r learn_sdk_version < .gandr-version
    export GANDR_SDK="$GANDR_HOME/versions/$learn_sdk_version"
fi
: "${GANDR_SDK:?Set GANDR_SDK to the installed version directory or source the Gandr home/env file}"
mkdir -p build
export GOOSE_HOME="$PWD/build/goose-home"
"$GANDR_SDK/toolchains/goose/goose" build --debug --stdlib "$GANDR_SDK/toolchains/goose/stdlib" -o build/native src/tree/website/snippets/GooseReferences.goose >&2
exec ./build/native
