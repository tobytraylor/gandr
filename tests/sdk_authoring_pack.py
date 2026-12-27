#!/usr/bin/env python3
"""Check shipped offline links and compile the guide's actual GSX examples."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
SDK = Path(os.environ.get('GANDR_AUTHORING_TEST_SDK', ROOT / 'build/tool-dist')).resolve()
OUT = Path(os.environ.get('GANDR_AUTHORING_TEST_OUT', ROOT / 'build/sdk-authoring-pack')).resolve()
assert OUT.is_relative_to(ROOT / 'build') and OUT != ROOT / 'build'
OUT.mkdir(parents=True, exist_ok=True)
(OUT / 'report.json').unlink(missing_ok=True)
manifest = json.loads((SDK / 'manifest.json').read_text())
subprocess.run(['python3', str(ROOT / 'scripts/check-tool-dist.py'), str(SDK)], check=True)
files = manifest['files']
required = ['AGENTS.md', 'SECURITY.md', 'docs/index.md', 'docs/authoring-guide.md',
            'docs/profile-matrix.md', 'docs/editor.md', 'docs/compatibility.md',
            'docs/reporting.md', 'examples/README.md']
for name in required:
    assert name in files, name
guide = SDK / 'docs/authoring-guide.md'
checked_links = []
for path in sorted((SDK / 'docs').glob('*.md')):
    original = ROOT / 'docs/sdk' / path.name
    assert path.read_bytes() == original.read_bytes(), f'stale shipped guide: {path.name}'
    for target in re.findall(r'\]\(([^)]+)\)', path.read_text()):
        if '://' in target or target.startswith('#'):
            continue
        destination = (path.parent / unquote(target.split('#')[0])).resolve()
        assert destination.is_relative_to(SDK) and destination.exists(), (path, target)
        checked_links.append([path.name, target])
assert (SDK / 'AGENTS.md').read_bytes() == (ROOT / 'packages/cli/sdk-agent-instructions.md').read_bytes()
snippets = re.findall(r'^```gsx\n(.*?)^```', guide.read_text(), re.M | re.S)
assert snippets, 'guide contains no checked canonical example'
with tempfile.TemporaryDirectory(prefix='gandr-offline-guide-') as folder:
    work = Path(folder)
    env = os.environ | {'GANDR_PROJECT_ROOT': str(SDK / 'framework'),
                        'GANDR_REPO_ROOT': str(SDK / 'framework'),
                        'GOOSE_HOME': str(work / 'goose-home')}
    for index, source in enumerate(snippets):
        entry = work / f'Example{index}.gsx'
        entry.write_text(source)
        generated = work / f'generated-{index}'
        command = [str(SDK / 'bin/gsxc'), str(entry), '--out', str(generated)]
        result = subprocess.run(command, cwd=work, env=env, capture_output=True)
        (OUT / f'example-{index}.stdout').write_bytes(result.stdout)
        (OUT / f'example-{index}.stderr').write_bytes(result.stderr)
        result.check_returncode()
        for generated_source in generated.glob('*.goose'):
            for line in generated_source.read_text().splitlines():
                if line.strip().startswith('import '):
                    assert str(ROOT) not in line or str(SDK) in line, line
report = {'status': 'passed', 'sdkVersion': manifest['components']['gandr']['version'],
          'sdkManifestSha256': hashlib.sha256((SDK / 'manifest.json').read_bytes()).hexdigest(),
          'offlineLinksChecked': checked_links, 'guideGsxExamplesCompiled': len(snippets),
          'installedGuidesMatchSource': True, 'nativeBrowserExecution': False}
(OUT / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
print('PASS version-matched offline guide links and real compiler examples')
