#!/usr/bin/env bash
set -euo pipefail

project_root="${PIXI_PROJECT_ROOT:-$(pwd -P)}"
sdk_home="${GANDR_PIXI_HOME:-$project_root/.pixi/gandr}"
installer_url="${GANDR_INSTALLER_URL:-https://github.com/tobytraylor/gandr/releases/download/beta/install.sh}"
version="${1:-${GANDR_VERSION:-}}"
distribution="${GANDR_DIST_URL:-}"
if [[ -z "$installer_url" || -z "$version" ]]; then
  printf '%s\n' 'Usage: GANDR_INSTALLER_URL=... GANDR_VERSION=... pixi run install' >&2
  exit 2
fi
case "$installer_url" in
  https://*|http://localhost:*|http://127.0.0.1:*|file:///*) ;;
  *) printf '%s\n' 'GANDR_INSTALLER_URL must use HTTPS or an explicit local test source.' >&2; exit 2 ;;
esac
mkdir -p -- "$sdk_home"
installer_tmp="$(mktemp "${TMPDIR:-/tmp}/gandr-pixi-install.XXXXXXXX.sh")"
trap 'rm -f -- "$installer_tmp"' EXIT
fetch_installer() {
  if curl --fail --silent --show-error --location --connect-timeout 15 --max-time 180 \
    --proto '=https,http,file' --output "$installer_tmp" -- "$installer_url"; then
    return 0
  fi
  case "$installer_url" in
    https://github.com/*/releases/download/*/*)
      command -v gh >/dev/null || {
        printf '%s\n' 'Private GitHub downloads require GitHub CLI: install gh and run gh auth login.' >&2
        return 1
      }
      release_path="${installer_url#https://github.com/}"
      repo="${release_path%%/releases/download/*}"
      release="${release_path#*/releases/download/}"
      tag="${release%%/*}"
      asset="${release#*/}"
      gh release download "$tag" --repo "$repo" --pattern "$asset" --output "$installer_tmp" --clobber
      ;;
    *)
      printf '%s\n' 'Unable to download Gandr installer; set GANDR_INSTALLER_URL to a reachable release or file URL.' >&2
      return 1
      ;;
  esac
}
fetch_installer
if [[ -n "$distribution" ]]; then
  GANDR_HOME="$sdk_home" GANDR_VERSION="$version" GANDR_DIST_URL="$distribution" bash "$installer_tmp"
else
  GANDR_HOME="$sdk_home" GANDR_VERSION="$version" bash "$installer_tmp"
fi
GANDR_HOME="$sdk_home" "$sdk_home/bin/gandr" sdk use "$version" "$project_root" >/dev/null
printf 'Installed Gandr %s under %s\n' "$version" "$sdk_home"
