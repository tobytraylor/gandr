#!/usr/bin/env bash
# Linux-x64 bootstrap only. Version selection/install policy lives in Goose.
set -euo pipefail
installer_base="${GANDR_DIST_URL:-__GANDR_DISTRIBUTION_URL__}"
installer_version="${GANDR_VERSION:-latest}"
installer_home="${GANDR_HOME:-${HOME:?HOME is required}/.gandr}"
if [[ "$installer_base" == __GANDR_DISTRIBUTION_URL__ ]]; then
  printf '%s\n' 'Set GANDR_DIST_URL or use the generated website installer.' >&2; exit 1
fi
if [[ "$(uname -s)/$(uname -m)" != Linux/x86_64 ]]; then
  printf '%s\n' 'This developer-preview installer supports Linux x86_64.' >&2; exit 1
fi
[[ "$installer_home" == /* ]] || { printf '%s\n' 'GANDR_HOME must be absolute.' >&2; exit 1; }
case "$installer_base" in https://*|http://localhost:*|http://127.0.0.1:*|file:///*) ;; *) printf '%s\n' 'Use HTTPS or an explicit local distribution source.' >&2; exit 1;; esac
installer_base="${installer_base%/}"
for installer_tool in curl tar sha256sum mktemp chmod mkdir cp mv rm; do
  command -v "$installer_tool" >/dev/null || { printf 'Missing prerequisite: %s\n' "$installer_tool" >&2; exit 1; }
done
installer_tmp="$(mktemp -d)"
trap 'rm -rf -- "$installer_tmp"' EXIT
fetch() {
  local url="$1" destination="$2" github_path repo release tag asset
  if [[ "$url" == https://github.com/*/releases/download/* ]]; then
    if curl --fail --silent --show-error --location --connect-timeout 15 --max-time 180 --max-filesize 134217728 --proto '=https' --output "$destination" -- "$url" 2>/dev/null; then return; fi
    github_path="${url#https://github.com/}"
    repo="${github_path%%/releases/download/*}"
    release="${github_path#*/releases/download/}"
    tag="${release%%/*}"; asset="${release#*/}"
    [[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ && "$tag" =~ ^[A-Za-z0-9.-]+$ && "$asset" != */* ]] || { printf '%s\n' 'Invalid GitHub release URL.' >&2; return 1; }
    command -v gh >/dev/null || { printf '%s\n' 'Private GitHub downloads require GitHub CLI: install gh and run gh auth login.' >&2; return 1; }
    gh release download "$tag" --repo "$repo" --pattern "$asset" --output "$destination" --clobber
  else
    curl --fail --silent --show-error --location --connect-timeout 15 --max-time 180 --max-filesize 134217728 --proto '=https,http,file' --output "$destination" -- "$url"
  fi
}
if [[ "$installer_version" == latest ]]; then
  installer_latest="$installer_base/latest"
  if [[ "$installer_base" == https://github.com/*/releases/download ]]; then installer_latest="$installer_base/beta/latest"; fi
  fetch "$installer_latest" "$installer_tmp/latest"
  IFS= read -r installer_version < "$installer_tmp/latest"
fi
[[ "$installer_version" =~ ^[0-9][A-Za-z0-9.-]{0,95}$ && "$installer_version" != *..* ]] || { printf '%s\n' 'Invalid SDK version.' >&2; exit 1; }
fetch "$installer_base/$installer_version/SHA256SUMS" "$installer_tmp/SHA256SUMS"
read -r installer_hash installer_filename < "$installer_tmp/SHA256SUMS"
[[ "$installer_hash" =~ ^[0-9a-f]{64}$ && "$installer_filename" == gandr-linux-x86_64.tar.gz ]] || { printf '%s\n' 'Invalid checksum metadata.' >&2; exit 1; }
fetch "$installer_base/$installer_version/gandr-linux-x86_64.tar.gz" "$installer_tmp/bundle.tar.gz"
(cd "$installer_tmp" && printf '%s  bundle.tar.gz\n' "$installer_hash" | sha256sum --check --status)
# Extract only the verified native bootstrap executable, never arbitrary paths.
tar -xOzf "$installer_tmp/bundle.tar.gz" sdk/bin/sdk-manager > "$installer_tmp/sdk-manager"
chmod 700 "$installer_tmp/sdk-manager"
export GANDR_HOME="$installer_home" GANDR_DIST_URL="$installer_base"
"$installer_tmp/sdk-manager" install "$installer_version"
mkdir -p -- "$installer_home/bin"
cp -- "$installer_home/versions/$installer_version/bin/sdk-manager" "$installer_home/bin/.sdk-manager-$$"
chmod 755 "$installer_home/bin/.sdk-manager-$$"
mv -f -- "$installer_home/bin/.sdk-manager-$$" "$installer_home/bin/sdk-manager"
cp -- "$installer_home/versions/$installer_version/sdk-shim" "$installer_home/bin/.gandr-$$"
chmod 755 "$installer_home/bin/.gandr-$$"
mv -f -- "$installer_home/bin/.gandr-$$" "$installer_home/bin/gandr"
printf '%s\n' "$installer_base" > "$installer_home/.source-$$"
mv -f -- "$installer_home/.source-$$" "$installer_home/source"
{ printf 'export GANDR_HOME=%q\n' "$installer_home"; printf 'export PATH=%q:"$PATH"\n' "$installer_home/bin"; } > "$installer_home/env"
printf '\nGandr %s installed. Existing project pins are unchanged.\n' "$installer_version"
printf 'Use it in this shell: source %q\n' "$installer_home/env"
printf 'Then run: gandr doctor\n'
