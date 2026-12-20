#!/usr/bin/env python3
"""Contributor assembly for the website's Worker/server-Wasm deployment."""
from pathlib import Path
import json
import re
import subprocess
import hashlib

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'build/cloudflare'
PROFILES = [
    ('functions', 'server_functions', 'server_function_model_rpc', None),
    ('records', 'async_records', 'record_function_model_rpc', None),
    ('loading', 'server-loading', 'server_loading_rpc', None),
    ('errored', 'server-errored', 'server_errored_rpc', None),
    ('reveal', 'server-reveal', 'server_reveal_rpc', None),
    ('dashboard', 'apps/dashboard', 'dashboard_model_rpc', None),
    ('actions', 'actions', 'action_model_rpc', None),
    ('inputs', 'compiled_async', 'compiled_async_server', ['/compiled-async/input/', '/compiled-async/run/']),
    ('stream', 'stream_output', 'compiled_stream_server', ['/demos/compiler-streaming']),
    ('stream-loading', 'async-core-batch/loading', 'loading_stream_server', ['/demos/loading-streaming']),
    ('dashboard-inputs', None, 'dashboard_backend', ['/apps/dashboard/backend/']),
    ('demo-sources', None, 'demo_sources', ['/source/a', '/source/b', '/source/hang', '/source/fail']),
]


def build_server():
    OUT.mkdir(parents=True, exist_ok=True)
    # Normalize generated package sources before combining profiles. Goose's
    # package identity includes the declared source spelling.
    task_root = (ROOT / 'packages/runtime/tasks').as_posix()
    directories = ('server_functions', 'compiled_async', 'stream_output', 'async-core-batch/loading',
                   'async_records', 'server-loading', 'server-errored', 'server-reveal', 'apps/dashboard', 'actions')
    for name in directories:
        destination = OUT / name
        destination.mkdir(parents=True, exist_ok=True)
        for source in (ROOT / 'build' / name).glob('*.goose'):
            data = source.read_text()
            data = re.sub(r'(import\s+async_tasks\s+from\s+")[^"]+(";)',
                          lambda m: m[1] + task_root + m[2], data)
            # The beta Worker admits four RPC frames per dispatcher; the
            # dashboard needs eight for its six independent panel requests.
            # native dispatchers retain their original sixteen-frame profile.
            if source.name.endswith('_rpc.goose'):
                if data.count('var frames:Frame[16];') != 1:
                    raise ValueError('Unsupported generated RPC frame layout: ' + str(source))
                capacity = 8 if name == 'apps/dashboard' else 4
                data = data.replace('var frames:Frame[16];', f'var frames:Frame[{capacity}];').replace('id%16', f'id%{capacity}')
            elif source.name == 'compiled_async_server.goose':
                data = data.replace('Frame[16]', 'Frame[4]').replace('id % 16', 'id % 4')
            (destination / source.name).write_text(data)
    tool = ROOT / '.tools/goose-to-wasm-v2026.6-10-linux-x64'
    template = (ROOT / 'website/cloudflare/server.goose.in').read_text()
    imports = []; handles = []; completes = []; disposes = []; writable = []; paths = []; prefixes = []; frame_limits = {}
    for name, directory, namespace, urls in PROFILES:
        source = str(OUT / directory) if directory else str(ROOT / ('website/host' if name == 'demo-sources' else 'examples/apps/dashboard'))
        module = namespace if directory or name == 'demo-sources' else 'Backend'
        imports.append(f'import {module} from {json.dumps(source)};')
        handles.append(f'if {namespace}::handle(id, ' + ('' if directory is None else '0, ') + 'path) { return; }')
        completes.append(f'if {namespace}::complete(id, tag, status, body) {{ return; }}')
        disposes.append(f'{namespace}::closed(id);')
        if name.startswith('stream'): writable.append(f'{namespace}::writable(id);')
        if urls is None:
            manifest = json.loads((ROOT / 'build' / directory / 'server-functions.json').read_text())
            paths.extend(f['url'] for f in manifest['functions'])
            if name == 'dashboard':
                for function in manifest['functions']: frame_limits[function['url'].rsplit('/', 1)[0]] = 8
        else:
            paths.extend(url for url in urls if not url.endswith('/'))
            prefixes.extend(url for url in urls if url.endswith('/'))
    imports.append('import action_model_rpc.action_model_support;')
    handles.insert(0, 'if path == "/server-actions/state" { var body: u8[>..] = []; action_model_support::state_html(body); r_reply_type(id, 200, 1, body); return; }')
    paths.append('/server-actions/state')
    replacements = {'@TASKS@': task_root, '@OUTPUT@': str(ROOT / 'packages/runtime/output'),
                    '@IMPORTS@': '\n'.join(imports), '@HANDLE@': '\n    '.join(handles),
                    '@COMPLETE@': '\n    '.join(completes), '@DISPOSE@': '\n    '.join(disposes),
                    '@WRITABLE@': '\n    '.join(writable)}
    data = template
    for marker, value in replacements.items(): data = data.replace(marker, value)
    entry = OUT / 'server.goose'; entry.write_text(data)
    wasm = OUT / 'server.wasm'
    subprocess.run([str(tool / 'bin/goosew'), str(entry), '--stdlib', str(tool / 'stdlib-web'),
                    '-O2', '--reachable-program', '--wasm-max-pages', '1536', '-o', str(wasm)],
                   cwd=ROOT, check=True)
    registry = [{'name': 'server', 'file': wasm.name, 'paths': paths, 'prefixes': prefixes, 'frameLimits': frame_limits,
                 'bytes': wasm.stat().st_size, 'sha256': hashlib.sha256(wasm.read_bytes()).hexdigest()}]
    (OUT / 'registry.json').write_text(json.dumps(registry, indent=2) + '\n')
    (OUT / 'registry.js').write_text('import module from "./server.wasm";\nexport default [{module,paths:' +
                                    json.dumps(paths) + ',prefixes:' + json.dumps(prefixes) + ',frameLimits:' + json.dumps(frame_limits) + '}];\n')
    print('Built server Wasm:', wasm.stat().st_size, 'bytes')



if __name__ == '__main__':
    build_server()
