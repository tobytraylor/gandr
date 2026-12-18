#!/usr/bin/env bash
set -euo pipefail
manager_home="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
export GANDR_HOME="$manager_home"
if [[ "${1:-}" == sdk ]]; then
  shift
  exec "$manager_home/bin/sdk-manager" "$@"
fi
selected_bundle="$("$manager_home/bin/sdk-manager" --resolve "$@")"
exec "$selected_bundle/gandr" "$@"
