#!/usr/bin/env bash
set -euo pipefail
export HOME=/tmp/gandr-proof-home GANDR_HOME=/tmp/gandr-proof-home/.gandr
export GANDR_DIST_URL=file:///input GOOSE_HOME=/tmp/gandr-goose-cache
mkdir -p "$HOME" /tmp/project-work
cd /tmp/project-work
! command -v python3
! command -v node
test ! -e /home/toby/dev/gandr
cat /etc/os-release
dpkg-query -W libc6 gcc libuv1-dev pkg-config curl
bash /input/install.sh
source "$GANDR_HOME/env"
gandr --version
gandr doctor
gandr new minimal --template=minimal
gandr check minimal
gandr plan minimal
gandr build minimal
gandr new site --template=filesystem-site
gandr check site
gandr build site
gandr export site
test -s site/build/gandr/static/index.html
test -s minimal/build/gandr/app.wasm
reference_sdk="$GANDR_HOME/versions/$(cat minimal/.gandr-version)"
unset GANDR_RELEASE_SDK
for reference in sync-signals async-loading server-call action; do
    bash /references/run.sh "$reference_sdk" /references "$reference" "/tmp/reference-$reference"
    cp "/tmp/reference-$reference/native-output.txt" "/proof/reference-$reference.txt"
done
gandr dev minimal > /proof/dev.stdout 2> /proof/dev.stderr &
server_pid=$!
trap 'kill "$server_pid" 2>/dev/null || true; wait "$server_pid" 2>/dev/null || true' EXIT
ready=0
for ((attempt=0; attempt<60; attempt++)); do
    if curl --fail --silent --show-error http://127.0.0.1:5590/ -o /proof/initial.html 2>/proof/curl.stderr; then ready=1; break; fi
    kill -0 "$server_pid"
    sleep 1
done
test "$ready" == 1
grep -q 'data-gs-text' /proof/initial.html
curl --fail --silent --show-error http://127.0.0.1:5590/app.wasm -o /proof/app.wasm
cmp minimal/build/gandr/app.wasm /proof/app.wasm
cp minimal/.gandr-version /proof/project-version
cp minimal/build/gandr/build-report.json /proof/build-report.json
cp "$GANDR_HOME/versions/$(cat minimal/.gandr-version)/manifest.json" /proof/installed-manifest.json
printf '%s\n' 'PASS clean Ubuntu installation, doctor, new/check/plan/build/export, native HTTP and exact Wasm delivery'
