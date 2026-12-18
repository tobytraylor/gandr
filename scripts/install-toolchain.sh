#!/usr/bin/env bash
set -euo pipefail
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$project_dir"
mkdir -p .tools/downloads

# Everything is installed inside this workspace. No system install or PATH changes.
if [[ ! -x .tools/goose-v2026.5-linux-x64/goose ]]; then
  curl -f -sS -L https://github.com/aardappel/goose/releases/download/v2026.5/goose-v2026.5-linux-x64.tar.gz -o .tools/downloads/goose-v2026.5-linux-x64.tar.gz
  python3 - <<'PY'
from pathlib import Path
import hashlib
archive = Path('.tools/downloads/goose-v2026.5-linux-x64.tar.gz')
if hashlib.sha256(archive.read_bytes()).hexdigest() != '2a35f7bc94b9c1d43c3afd1c411b72dfa40449a9ae5e1d24d9c89eb21a99f9f6':
    raise SystemExit('Goose release checksum mismatch')
PY
  tar -xzf .tools/downloads/goose-v2026.5-linux-x64.tar.gz -C .tools
fi
if [[ ! -x .tools/goose-to-wasm-v2026.5-2-linux-x64/bin/goosew ]]; then
  curl -f -sS -L https://github.com/mewhhaha/goose-to-wasm/releases/download/v2026.5-2/goose-to-wasm-v2026.5-2-linux-x64.tar.gz -o .tools/downloads/goose-to-wasm-v2026.5-2-linux-x64.tar.gz
  python3 - <<'PY'
from pathlib import Path
import hashlib
archive = Path('.tools/downloads/goose-to-wasm-v2026.5-2-linux-x64.tar.gz')
if hashlib.sha256(archive.read_bytes()).hexdigest() != '32a35bcc7ffad1af306399e1ec3e3647075c593f6b6448e17556573e8a0127aa':
    raise SystemExit('Goose Wasm release checksum mismatch')
PY
  tar -xzf .tools/downloads/goose-to-wasm-v2026.5-2-linux-x64.tar.gz -C .tools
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
