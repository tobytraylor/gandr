#!/usr/bin/env python3
"""Exercise GitHub release URL resolution and authenticated fallback locally.

Transport shims use a real packaged SDK; no GitHub service or listener is started.
Actual hosted-download verification remains a separate publication step.
"""
from pathlib import Path
import argparse
import json
import os
import subprocess
import textwrap

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--downloads', type=Path, required=True)
args = parser.parse_args()
downloads = args.downloads.resolve()
out = ROOT / 'build/sdk-github-proof'
out.mkdir(parents=True, exist_ok=True)
transport = out / 'transport'
transport.mkdir(exist_ok=True)
shim = textwrap.dedent('''\
#!/usr/bin/env python3
import json,os,pathlib,shutil,sys
args=sys.argv[1:];tool=pathlib.Path(sys.argv[0]).name
def option(name):return args[args.index(name)+1]
if tool=='curl':
    url=args[-1];prefix='https://github.com/tobytraylor/gandr/releases/download/'
    assert url.startswith(prefix),url
    tag,asset=url[len(prefix):].split('/')
    destination=option('--output')
else:
    assert args[:2]==['release','download'],args
    assert option('--repo')=='tobytraylor/gandr',args
    tag=args[2];asset=option('--pattern');destination=option('--output')
with open(os.environ['SDK_TRANSPORT_LOG'],'a') as log:
    log.write(json.dumps({'tool':tool,'tag':tag,'asset':asset})+'\\n')
if tool=='curl' and os.environ['SDK_TRANSPORT_MODE']=='private':sys.exit(22)
assert tool!='gh' or os.environ['SDK_TRANSPORT_MODE']=='private'
source=pathlib.Path(os.environ['SDK_FIXTURES'])
source=source/'latest' if tag=='beta' and asset=='latest' else source/tag/asset
shutil.copyfile(source,destination)
''')
for name in ('curl', 'gh'):
    path = transport / name
    path.write_text(shim)
    path.chmod(0o755)

version = (downloads / 'latest').read_text().strip()
checks = []
for mode in ('private', 'public'):
    home = out / (mode + '-home')
    assert not home.exists(), f'Retain prior proof; use a fresh {home}'
    log = out / (mode + '-transport.jsonl')
    env = os.environ | {
        'PATH': str(transport) + os.pathsep + os.environ['PATH'],
        'GANDR_HOME': str(home), 'SDK_FIXTURES': str(downloads),
        'SDK_TRANSPORT_LOG': str(log), 'SDK_TRANSPORT_MODE': mode,
        'GANDR_TEST_RESULTS_DIR': 'build',
    }
    env.pop('GANDR_DIST_URL', None)
    env.pop('GANDR_VERSION', None)
    commands = [
        ('install', ['bash', str(downloads / 'install.sh')]),
        ('version', [str(home / 'bin/gandr'), '--version']),
        ('update', [str(home / 'bin/gandr'), 'sdk', 'update']),
    ]
    for label, command in commands:
        result = subprocess.run(command, cwd=out, env=env, capture_output=True, text=True)
        (out / f'{mode}-{label}.log').write_text(result.stdout + result.stderr)
        assert result.returncode == 0, (mode, label, result.stderr)
        if label == 'version':
            assert version in result.stdout
    assert (home / 'source').read_text().strip() == 'https://github.com/tobytraylor/gandr/releases/download'
    assert (home / 'default').read_text().strip() == version
    observations = [json.loads(line) for line in log.read_text().splitlines()]
    assert any(item['tag'] == 'beta' and item['asset'] == 'latest' for item in observations)
    assert any(item['tag'] == version and item['asset'] == 'gandr-linux-x86_64.tar.gz' for item in observations)
    assert any(item['tool'] == 'gh' for item in observations) == (mode == 'private')
    checks.append({'mode': mode, 'install': True, 'update': True, 'version': version,
                   'authenticatedFallback': mode == 'private'})
(out / 'report.json').write_text(json.dumps({'checks': checks, 'mockTransports': True,
                                            'listenerStarted': False, 'fullSuiteRun': False}, indent=2) + '\n')
print('PASS GitHub beta metadata/version assets, private authentication fallback and public install/update')
