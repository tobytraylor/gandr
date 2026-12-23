"""Keep the website's native include planner matched to the shared GSX parser."""
from pathlib import Path
import subprocess
import sys


def ensure(root: Path) -> Path:
    planner = root / 'build/example-includes'
    subprocess.run([
        sys.executable, str(root / 'scripts/compiler_bootstrap.py'),
        '--output', str(planner),
        *[part for path in ('website/buildtools/example_includes.goose',
            'packages/compiler', 'packages/runtime/tasks/third_party/goose_text',
            'scripts/goose', 'scripts/compiler_bootstrap.py')
          for part in ('--input', str(root / path))],
        '--tool', str(root / '.tools/goose-v2026.6-linux-x64/goose'),
        '--tool', str(root / '.tools/goose-v2026.6-linux-x64/stdlib'),
        '--', str(root / 'scripts/goose'), 'build', '--debug', '--stdlib',
        str(root / '.tools/goose-v2026.6-linux-x64/stdlib'), '-o', '{output}',
        str(root / 'website/buildtools/example_includes.goose')],
        cwd=root, check=True)
    return planner
