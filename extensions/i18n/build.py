#!/usr/bin/env python3
"""Build capabilities only; all catalog parsing/emission lives in Goose."""
from pathlib import Path
import argparse
import hashlib
import json
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
PACKAGE = ROOT / 'extensions/i18n'
OUTPUT = ROOT / 'build/packages/i18n'
GOOSE = ROOT / 'scripts/goose'
WASM = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'


def run(command):
    subprocess.run([str(item) for item in command], cwd=ROOT, check=True)


def build(generate_only=False, wasm=False):
    OUTPUT.mkdir(parents=True, exist_ok=True)
    run([sys.executable, ROOT / 'scripts/compiler_bootstrap.py',
         '--output', OUTPUT / 'generate', '--input', PACKAGE / 'src/generate.goose',
         '--input', GOOSE, '--tool', ROOT / '.tools/goose-v2026.6-linux-x64/goose',
         '--tool', ROOT / '.tools/goose-v2026.6-linux-x64/stdlib', '--',
         GOOSE, 'build', '--debug', '-o', '{output}', PACKAGE / 'src/generate.goose'])
    def fingerprints():
        inputs = [PACKAGE / 'catalog.json', PACKAGE / 'src/generate.goose', *sorted((PACKAGE / 'messages').glob('*.json'))]
        return {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest() for p in inputs}
    captured=fingerprints()
    generator_hash=hashlib.sha256((OUTPUT/'generate').read_bytes()).hexdigest()
    manifest_path=OUTPUT/'manifest.json';generated=OUTPUT/'messages.goose'
    try:previous=json.loads(manifest_path.read_text())
    except (OSError,ValueError):previous={}
    if (previous.get('inputs')==captured and previous.get('generatorSha256')==generator_hash
            and generated.is_file() and previous.get('generatedSha256')==hashlib.sha256(generated.read_bytes()).hexdigest()):
        print('Reused generated i18n messages')
    else:
        run([OUTPUT / 'generate', PACKAGE / 'catalog.json', generated])
    if fingerprints()!=captured or hashlib.sha256((OUTPUT/'generate').read_bytes()).hexdigest()!=generator_hash:
        raise RuntimeError('i18n inputs changed during generation; manifest withheld')
    manifest = {'format': 'typed-messages-v1-icu-bounded', 'scope': 'explicit-locale interpolation plus bounded ICU select/integer-cardinal plural; no GSX integration',
                'inputs': captured, 'generatorSha256': generator_hash,
                'generatedSha256': hashlib.sha256(generated.read_bytes()).hexdigest()}
    data=json.dumps(manifest, indent=2)+'\n'
    if not manifest_path.is_file() or manifest_path.read_text()!=data:
        temporary=manifest_path.with_suffix('.json.tmp');temporary.write_text(data);temporary.replace(manifest_path)
    if generate_only:
        return
    example = PACKAGE / 'examples/Messages.goose'
    run([GOOSE, 'build', '--debug', '-o', OUTPUT / 'example', example])
    observed = subprocess.check_output([str(OUTPUT / 'example')], cwd=ROOT)
    (OUTPUT / 'example.stdout').write_bytes(observed)
    sys.stdout.buffer.write(observed)
    variants = PACKAGE / 'examples/Variants.goose'
    run([GOOSE, 'build', '--debug', '-o', OUTPUT / 'variants', variants])
    variant_observed = subprocess.check_output([str(OUTPUT / 'variants')], cwd=ROOT)
    (OUTPUT / 'variants.stdout').write_bytes(variant_observed)
    if variant_observed != (PACKAGE / 'tests/variants.expected.txt').read_bytes():
        raise RuntimeError('Variants.goose output differs from tests/variants.expected.txt')
    print(variant_observed.decode(), end='')
    if wasm:
        run([WASM / 'bin/goosew', example, '--stdlib', WASM / 'stdlib-web',
             '-O2', '--wasm-max-pages', '256', '-o', OUTPUT / 'example.wasm'])
        run([WASM / 'bin/goosew', variants, '--stdlib', WASM / 'stdlib-web',
             '-O2', '--wasm-max-pages', '256', '-o', OUTPUT / 'variants.wasm'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--generate-only', action='store_true')
    parser.add_argument('--wasm', action='store_true', help='also compile the same example to browser Wasm')
    args = parser.parse_args()
    build(args.generate_only, args.wasm)
