#!/usr/bin/env bash
set -euo pipefail

# B173 focused proof: generated protected RPC hides RequestContext from the
# wire while retaining the native request identity in the async program.
repo="$(cd "$(dirname "$0")/.." && pwd)"
fixture="$repo/build/auth-context/generated"
rm -rf "$fixture"
mkdir -p "$fixture"
"$repo/scripts/gsxc" "$repo/tests/fixtures/auth-context/App.gsx" --root App --actions \
  --functions "$repo/tests/fixtures/auth-context/Functions.gsx" \
  --server-functions "$repo/tests/fixtures/auth-context/Server.gsx" \
  --support "$repo/tests/fixtures/auth-context/Support.goose" \
  --namespace auth_context --out "$fixture" >/tmp/gandr-auth-context-compiler.log
native="$repo/build/auth-context/native"
"$repo/scripts/goose" build --debug -o "$native" "$repo/tests/fixtures/auth-context/main.goose" >/tmp/gandr-auth-context-native-build.log
"$native" >"$repo/build/auth-context/native-output.txt"
grep -q 'PASS generated RequestContext survives async suspension and reverse completion' "$repo/build/auth-context/native-output.txt"
python3 "$repo/scripts/build-auth.py" >/tmp/gandr-auth-context-build.log
manifest="$repo/build/auth-app/generated/server-functions.json"
rpc="$repo/build/auth-app/generated/auth_app_rpc.goose"
tasks="$repo/build/auth-app/generated/auth_app_tasks.goose"
browser="$repo/build/auth-app/generated/auth_app_browser_tasks.goose"
grep -q '"name":"loadProtected".*"arguments":\[\]' "$manifest"
grep -q 'context_required(function)' "$rpc"
grep -q 'auth_app_support::context_valid(id,port)' "$rpc"
grep -q 'begin_arguments(function,args\[\.\.arity(function)\],r_now(),model::DEFAULT_TIMEOUT_MS,payloads,id)' "$rpc"
grep -q 'm.context' "$tasks"
if grep -q 'RequestContext' "$browser"; then
    echo "RequestContext leaked into browser code" >&2
    exit 1
fi
if grep -q '"name":"loadProtected".*RequestContext' "$manifest"; then
    echo "RequestContext leaked into the public manifest" >&2
    exit 1
fi
# Context declarations are intentionally bounded to the server action profile.
if "$repo/scripts/gsxc" "$repo/tests/fixtures/auth-context/BadClient.gsx" --async --support "$repo/tests/fixtures/auth-context/Support.goose" --namespace bad_client --out "$(mktemp -d)" >/tmp/gandr-auth-context-client.log 2>&1; then
    echo "client RequestContext declaration unexpectedly compiled" >&2
    exit 1
fi
grep -q 'RequestContext is currently supported only' /tmp/gandr-auth-context-client.log
if "$repo/scripts/gsxc" "$repo/tests/fixtures/auth-context/App.gsx" --root App --actions \
  --functions "$repo/tests/fixtures/auth-context/Functions.gsx" \
  --server-functions "$repo/tests/fixtures/auth-context/BadNonFirstServer.gsx" \
  --support "$repo/tests/fixtures/auth-context/Support.goose" \
  --namespace auth_context_bad --out "$(mktemp -d)" >/tmp/gandr-auth-context-nonfirst.log 2>&1; then
    echo "non-first RequestContext declaration unexpectedly compiled" >&2
    exit 1
fi
grep -q 'RequestContext must be the first parameter' /tmp/gandr-auth-context-nonfirst.log
if "$repo/scripts/gsxc" "$repo/tests/fixtures/auth-context/App.gsx" --root App --actions \
  --functions "$repo/tests/fixtures/auth-context/Functions.gsx" \
  --server-functions "$repo/tests/fixtures/auth-context/BadReturnServer.gsx" \
  --support "$repo/tests/fixtures/auth-context/Support.goose" \
  --namespace auth_context_bad_return --out "$(mktemp -d)" >/tmp/gandr-auth-context-return.log 2>&1; then
    echo "RequestContext result unexpectedly compiled" >&2
    exit 1
fi
grep -q 'RequestContext is a private input and cannot be a function result' /tmp/gandr-auth-context-return.log
echo "auth context proof passed"
