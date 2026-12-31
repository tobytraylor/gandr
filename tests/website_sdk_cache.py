#!/usr/bin/env python3
"""Small packaging/cache integration: real archive writer, bounded fixture SDK."""
from pathlib import Path
import importlib.util
import json
import shutil
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('site_sdk', ROOT/'website/buildtools/sdk_downloads.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
with tempfile.TemporaryDirectory(prefix='website-sdk-cache-',dir=ROOT/'build') as raw:
    root=Path(raw);module.ROOT=root
    for name in ('scripts','packages','website/host'):(root/name).mkdir(parents=True)
    (root/'packages/version').write_text('one')
    for name in ('scripts/package-sdk-downloads.py','scripts/install.sh','website/host/sdk_downloads.goose.in'):
        shutil.copy2(ROOT/name,root/name)
    # A tiny producer isolates orchestration from recompiling the eight tools.
    (root/'scripts/package-tool-dist.py').write_text('''from pathlib import Path
import hashlib,json
r=Path(__file__).resolve().parents[1];b=r/'build/tool-dist';b.mkdir(parents=True,exist_ok=True)
p=r/'build/count';p.write_text(str(int(p.read_text())+1) if p.exists() else '1')
v=(r/'packages/version').read_text();(b/'VERSION').write_text('0.1.0-test.'+v+'\\n');(b/'gandr').write_text(v);(b/'gandr').chmod(0o755)
(b/'manifest.json').write_text(json.dumps({'files':{n:{'sha256':hashlib.sha256((b/n).read_bytes()).hexdigest()} for n in ['VERSION','gandr']}}))
''')
    for name in ('.tools/goose-v2026.6-linux-x64/tcclib/runtime',
                 '.tools/goose-v2026.6-linux-x64/LICENSE',
                 '.tools/goose-v2026.6-linux-x64/licenses/tinycc/COPYING',
                 '.tools/goose-to-wasm-v2026.6-10-linux-x64/LICENSE'):
        p=root/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text('fixture tool input')
    module.build()
    count=root/'build/count';assert count.read_text()=='1'
    archive=next((root/'build/sdk-downloads').glob('*/*.tar.gz'));stamp=archive.stat().st_mtime_ns
    module.build();assert count.read_text()=='1' and archive.stat().st_mtime_ns==stamp
    tools=module._toolchain_paths(ROOT,orchestration=False)
    assert ROOT/'website/buildtools/session.py' not in tools
    assert ROOT/'scripts/gandr_build_cache.py' not in tools
    assert ROOT/'.tools/goose-v2026.6-linux-x64/goose' in tools
    unrelated=root/'scripts/website-only.py';unrelated.write_text('# not used by the SDK\n')
    module.build();assert count.read_text()=='1' and archive.stat().st_mtime_ns==stamp
    # Launcher dependencies come from actual scripts, including nested tools.
    launcher=root/'scripts/compiler-wrapper';launcher.write_text('#!/usr/bin/env bash\n"$project_dir/scripts/helper.py" "$project_dir/tools/compiler.goose" "$project_dir/website/examples/catalog.goose"\n')
    (root/'scripts/helper.py').write_text('pass\n')
    closure=module.recipe_inputs(root,'scripts/compiler-wrapper')
    assert 'scripts/helper.py' in closure and 'tools/compiler.goose' in closure
    assert 'website/examples/catalog.goose' in closure
    page=root/'website/routes/intro.md';page.parent.mkdir();page.write_text('unrelated lesson')
    module.build();assert count.read_text()=='1' and archive.stat().st_mtime_ns==stamp
    archive.write_bytes(b'corrupt')
    # Immutable release guard still rejects a damaged existing version. Keep
    # that evidence and recover by removing the corrupt generated archive.
    try:module.build()
    except subprocess.CalledProcessError:pass
    else:raise AssertionError('corrupt immutable archive accepted')
    archive.unlink();module.build();assert archive.read_bytes()[:2]==b'\x1f\x8b'
    assert count.read_text()=='1'
    (root/'packages/version').write_text('two');module.build();assert count.read_text()=='2'
    (root/'build/tool-dist/gandr').write_text('tampered');module.build();assert count.read_text()=='3'
    module.build(force=True);assert count.read_text()=='4'
print('PASS website SDK packaging/archive cache, unrelated prose reuse, input/output invalidation and force')
