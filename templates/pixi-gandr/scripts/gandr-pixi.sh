#!/usr/bin/env bash
set -euo pipefail

project_root="${PIXI_PROJECT_ROOT:-$(pwd -P)}"
sdk_home="${GANDR_PIXI_HOME:-$project_root/.pixi/gandr}"
launcher="$sdk_home/bin/gandr"
if [[ ! -x "$launcher" ]]; then
  printf '%s\n' "Gandr is not installed in $sdk_home." >&2
  printf '%s\n' 'Set GANDR_INSTALLER_URL and GANDR_VERSION, then run: pixi run install' >&2
  exit 1
fi
export GANDR_HOME="$sdk_home"
exec "$launcher" "$@"
