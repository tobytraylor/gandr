#!/usr/bin/env python3
"""Reuse matched SDK bundles/downloads until their declared inputs change."""
from pathlib import Path
import os
import argparse
import subprocess
import json
import sys
import fcntl

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
from session import _source_files, _source_digest, _toolchain_paths, _environment_digest, recipe_inputs
from gandr_build_cache import run_cached_stage

# Inputs shipped by package-tool-dist and inputs to its command bootstraps.
# Website pages, ordinary Learn prose, tests and unrelated examples are absent.
BUNDLE_INPUTS = ("packages", "bindings", "third_party", "config",
                 "docs/guide", "docs/diagnostics", "docs/sdk", "templates",
                 "extensions/prompts", "build/config/ports.goose", "LICENSE", "NOTICE", "SECURITY.md")


def ensure_bundle(*, force=False):
    bundle = ROOT / 'build/tool-dist'
    # Follow the packager and its command launchers, rather than treating every
    # unrelated contributor script/website generator as an SDK input.
    sources = (*BUNDLE_INPUTS, *recipe_inputs(ROOT, 'scripts/package-tool-dist.py'))
    # The packager refreshes build/gsxc itself. Its authored inputs are above;
    # tracking that generated binary as an input would reject a cold bootstrap.
    tools = [p for p in _toolchain_paths(ROOT, orchestration=False) if p.exists() and p != ROOT/'build/gsxc']
    tools += [ROOT/'.tools/goose-v2026.6-linux-x64/tcclib',
              ROOT/'.tools/goose-v2026.6-linux-x64/LICENSE',
              ROOT/'.tools/goose-v2026.6-linux-x64/licenses/tinycc/COPYING',
              ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64/LICENSE']
    before = _source_digest(ROOT, sources)
    def package_bundle():
        subprocess.run([sys.executable, str(ROOT/'scripts/package-tool-dist.py')], cwd=ROOT, check=True)
        if _source_digest(ROOT, sources) != before:
            raise RuntimeError('SDK source inventory changed during packaging')
    result = run_cached_stage(
        'sdk-bundle', inputs=[*_source_files(ROOT, sources), *tools],
        outputs=[], output_dirs=[bundle], root=ROOT, cache_dir=ROOT/'build/cache/website-sdk',
        context={'recipe': 'website-sdk-v1', 'sources': before,
                 'environment': _environment_digest()}, force=force,
        run=package_bundle)
    if _source_digest(ROOT, sources) != before:
        raise RuntimeError('SDK source inventory changed during cache validation')
    print('SDK bundle:', result.status, '(' + result.reason + ')')
    return bundle


def _build(bundle=None, *, force=False):
    bundle = Path(bundle).resolve() if bundle is not None else ensure_bundle(force=force)
    base = os.environ.get('GANDR_RELEASE_BASE_URL', 'http://localhost:5575/downloads/sdk')
    output = ROOT/'build/sdk-downloads'
    version = (bundle/'VERSION').read_text().strip()
    # Only the current release is an output; older immutable archives are kept.
    outputs = [output/'manifest.json', output/'install.sh', output/'latest',
               output/version/'SHA256SUMS', output/version/'gandr-linux-x86_64.tar.gz']
    result = run_cached_stage(
        'sdk-downloads', inputs=[bundle, ROOT/'scripts/package-sdk-downloads.py',
                                ROOT/'scripts/install.sh', Path(__file__)],
        outputs=outputs, root=ROOT, cache_dir=ROOT/'build/cache/website-sdk',
        context={'baseUrl': base}, force=force,
        run=lambda: subprocess.run([sys.executable, str(ROOT/'scripts/package-sdk-downloads.py'),
                                    '--base-url', base, '--bundle', str(bundle)],
                                   cwd=ROOT, check=True, stdout=subprocess.DEVNULL))
    print('SDK download archives:', result.status, '(' + result.reason + ')')
    data = json.loads((output/'manifest.json').read_text())
    assets = data['assets']
    template = (ROOT/'website/host/sdk_downloads.goose.in').read_text()
    for label, url in [('INSTALLER', '/downloads/sdk/install.sh'), ('LATEST', '/downloads/sdk/latest'),
                       ('SUMS', f'/downloads/sdk/{version}/SHA256SUMS'),
                       ('ARCHIVE', f'/downloads/sdk/{version}/gandr-linux-x86_64.tar.gz')]:
        item = assets[url]
        template = template.replace('@@'+label+'_PATH@@', item['file']).replace('@@'+label+'_HASH@@', item['sha256'])
    template = template.replace('@@VERSION@@', version)
    handler = output/'sdk_downloads.goose'
    if not handler.is_file() or handler.read_text() != template:
        handler.write_text(template)
    print('SDK download handler:', version)


def build(bundle=None, *, force=False):
    cache = ROOT/'build/cache/website-sdk'
    cache.mkdir(parents=True, exist_ok=True)
    with (cache/'publication.lock').open('a+') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        _build(bundle, force=force)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--bundle', type=Path)
    parser.add_argument('--rebuild', action='store_true', help='Refresh SDK and archives even with valid cache entries')
    args = parser.parse_args()
    build(args.bundle, force=args.rebuild)
