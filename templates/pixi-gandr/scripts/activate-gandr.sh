#!/usr/bin/env bash
# Pixi activation hook. It is safe before `pixi run install`: an absent SDK
# simply leaves PATH unchanged until the next shell activation.
project_root="${PIXI_PROJECT_ROOT:-$(pwd -P)}"
sdk_home="${GANDR_PIXI_HOME:-$project_root/.pixi/gandr}"
export GANDR_HOME="$sdk_home"
if [[ -d "$sdk_home/bin" ]]; then
  export PATH="$sdk_home/bin:$PATH"
fi
