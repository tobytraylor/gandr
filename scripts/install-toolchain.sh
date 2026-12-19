#!/usr/bin/env bash
set -euo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$project_dir"
mkdir -p .tools/downloads

# Everything is installed inside this workspace. No system install or PATH changes.
if [[ ! -x .tools/goose-v2026.6-linux-x64/goose ]]; then
  curl -f -sS -L https://github.com/aardappel/goose/releases/download/v2026.6/goose-v2026.6-linux-x64.tar.gz -o .tools/downloads/goose-v2026.6-linux-x64.tar.gz
  python3 - <<'PY'
from pathlib import Path
import hashlib
archive = Path('.tools/downloads/goose-v2026.6-linux-x64.tar.gz')
if hashlib.sha256(archive.read_bytes()).hexdigest() != '76a4b32b72f8af6e2dbe117a7bcb39318a95781c1f0292e27bc946a83702640b':
    raise SystemExit('Goose release checksum mismatch')
PY
  tar -xzf .tools/downloads/goose-v2026.6-linux-x64.tar.gz -C .tools
fi
if [[ ! -x .tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew ]]; then
  curl -f -sS -L https://github.com/mewhhaha/goose-to-wasm/releases/download/v2026.6-10/goose-to-wasm-v2026.6-10-linux-x64.tar.gz -o .tools/downloads/goose-to-wasm-v2026.6-10-linux-x64.tar.gz
  python3 - <<'PY'
from pathlib import Path
import hashlib
archive = Path('.tools/downloads/goose-to-wasm-v2026.6-10-linux-x64.tar.gz')
if hashlib.sha256(archive.read_bytes()).hexdigest() != 'b82c4d414c970dad8f34e13b17707ba4d6f62cafcc01210b85fed7e30bb405a3':
    raise SystemExit('Goose Wasm release checksum mismatch')
PY
  tar -xzf .tools/downloads/goose-to-wasm-v2026.6-10-linux-x64.tar.gz -C .tools
fi
if [[ ! -d .tools/research/goose-net ]]; then
  git clone --depth 1 --branch v1.8.8 https://github.com/josephheinz/goose-net.git .tools/research/goose-net
fi
python3 - <<'PY'
import subprocess
actual = subprocess.check_output(['git', '-C', '.tools/research/goose-net', 'rev-parse', 'HEAD'], text=True).strip()
if actual != 'f9b7902809899dd1c608680688ab82885f577a76':
    raise SystemExit('Unexpected goose-net revision; preserve the checkout and resolve its version before building')
PY
printf 'Prototype tools ready. Run: python3 scripts/build-interop.py\n'
