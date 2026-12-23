"""Contributor orchestration for the Goose-written website sitemap generator."""
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def generate(plan: Path, output: Path) -> None:
    source = ROOT / 'website/buildtools/sitemap.goose'
    binary = ROOT / 'build/website-sitemap'
    toolchain = ROOT / '.tools/goose-v2026.6-linux-x64'
    output.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        sys.executable, str(ROOT / 'scripts/compiler_bootstrap.py'),
        '--output', str(binary), '--input', str(source),
        '--input', str(ROOT / 'packages/compiler/common.goose'),
        '--input', str(ROOT / 'packages/runtime/tasks/third_party/goose_text'),
        '--input', str(ROOT / 'packages/routing/query/third_party/goose-url'),
        '--input', str(ROOT / 'scripts/goose'),
        '--tool', str(toolchain / 'goose'), '--tool', str(toolchain / 'stdlib'),
        '--', str(ROOT / 'scripts/goose'), 'build', '--debug', '--stdlib',
        str(toolchain / 'stdlib'), '-o', '{output}', str(source),
    ], cwd=ROOT, check=True)
    subprocess.run([str(binary), str(plan.resolve()), str(output.resolve())], cwd=ROOT, check=True)
