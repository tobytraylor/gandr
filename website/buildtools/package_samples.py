#!/usr/bin/env python3
"""Build and validate deterministic source archives for complete samples."""
from hashlib import sha256
import json
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[2]
def digest(data):
    return sha256(data).hexdigest()

def write_entry(archive, name, data):
    info = ZipInfo(name, (1980, 1, 1, 0, 0, 0))
    info.compress_type = ZIP_DEFLATED
    info.external_attr = 0o100644 << 16
    archive.writestr(info, data)

for name,label in [('todo','Todo'),('dashboard','Dashboard')]:
    APP=ROOT/'examples/apps'/name
    OUT=ROOT/('build/sample-downloads' if name=='todo' else 'build/dashboard-downloads')
    ARCHIVE=OUT/(name+'-source.zip')
    FILES=json.loads((APP/'app.json').read_text())['exampleFiles']
    if not FILES or len(set(FILES))!=len(FILES):raise SystemExit('sample exampleFiles must be non-empty and unique')
    OUT.mkdir(parents=True, exist_ok=True)
    instruction = (
        f'Gandr {label} sample\n\n'
        'This archive contains the exact authored files used by the Gandr website.\n'
        f'Extract the examples/apps/{name}/ directory into a Gandr source checkout,\n'
        f'then run: python3 examples/apps/{name}/build.py\n'
        'The sample currently requires that checkout and the native Goose toolchain;\n'
        'it is not an independently installable Gandr distribution.\n\n'
        'License: Apache License 2.0. Gandr and Goose attribution and notices remain\n'
        'in the source checkout and the included LICENSE-APACHE-2.0.txt.\n'
    ).encode()
    staged = ARCHIVE.with_suffix('.zip.tmp')
    with ZipFile(staged, 'w', compression=ZIP_DEFLATED) as archive:
        for relative in FILES:
            source = APP / relative
            if Path(relative).is_absolute() or '\\' in relative or not source.is_file() or source.is_symlink() or '..' in Path(relative).parts or not source.resolve().is_relative_to(APP.resolve()):
                raise SystemExit('invalid or missing sample file: ' + relative)
            write_entry(archive, f'examples/apps/{name}/' + relative, source.read_bytes())
        write_entry(archive, 'GANDR-SAMPLE-INSTRUCTIONS.txt', instruction)
        write_entry(archive, 'LICENSE-APACHE-2.0.txt', (ROOT / 'LICENSE').read_bytes())
    if staged.stat().st_size > 1048576:
        raise SystemExit('sample archive exceeds the 1 MiB serving budget')
    staged.replace(ARCHIVE)

    with ZipFile(ARCHIVE) as archive:
        names = archive.namelist()
        expected = [f'examples/apps/{name}/' + item for item in FILES]
        if names != expected + ['GANDR-SAMPLE-INSTRUCTIONS.txt', 'LICENSE-APACHE-2.0.txt']:
            raise SystemExit('sample archive names/order mismatch')
        for item in FILES:
            if archive.read(f'examples/apps/{name}/' + item) != (APP / item).read_bytes():
                raise SystemExit('sample archive source mismatch: ' + item)

    manifest = {
        'format': 1, 'name': f'gandr-{name}-source', 'archive': str(ARCHIVE.relative_to(ROOT)),
        'url': f'/downloads/samples/{name}-source.zip', 'bytes': ARCHIVE.stat().st_size,
        'sha256': digest(ARCHIVE.read_bytes()),
        'files': [{'path': f'examples/apps/{name}/' + item,
                   'sha256': digest((APP / item).read_bytes()),
                   'bytes': (APP / item).stat().st_size} for item in FILES],
        'instructions': f'Extract into a Gandr checkout, then run python3 examples/apps/{name}/build.py.',
    }
    (OUT / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    template = (ROOT / 'website/host/sample_downloads.goose.in').read_text()
    if name!='todo':template=template.replace('sample_downloads','dashboard_downloads').replace('todo-source','dashboard-source')
    template = template.replace('@@ARCHIVE_PATH@@', str(ARCHIVE.relative_to(ROOT)))
    template = template.replace('@@ARCHIVE_HASH@@', manifest['sha256'])
    template = template.replace('@@MANIFEST_PATH@@', str((OUT / 'manifest.json').relative_to(ROOT)))
    template = template.replace('@@MANIFEST_HASH@@', digest((OUT / 'manifest.json').read_bytes()))
    (OUT / ('sample_downloads.goose' if name=='todo' else 'dashboard_downloads.goose')).write_text(template)
    print(ARCHIVE)

# Standalone project sample: explicit authored files, no app.json required.
name = 'filesystem-site'; APP = ROOT / 'examples/apps' / name
OUT = ROOT / 'build/filesystem-site-downloads'; ARCHIVE = OUT / (name + '-source.zip')
FILES = ['README.md', 'build.goose', 'app.css', 'components.gsx',
         'routes/about.gsx', 'routes/blog/(blog).gsx', 'routes/counter.gsx', 'routes/index.gsx',
         'routes/learn.gsx', 'routes/learn/(learn).gsx', 'routes/learn/counter.gsx',
         'routes/learn/article.gsx', 'routes/learn/article/(article).md']
for relative in FILES:
    source = APP / relative
    if Path(relative).is_absolute() or '\\' in relative or '..' in Path(relative).parts or not source.is_file() or source.is_symlink() or not source.resolve().is_relative_to(APP.resolve()):
        raise SystemExit('invalid or missing filesystem-site source file: ' + relative)
OUT.mkdir(parents=True, exist_ok=True)
instruction = ('Gandr Filesystem-site sample\n\nExtract this archive, enter its project directory, then run:\n'
               '  cd examples/apps/filesystem-site\n  gandr check\n  gandr build\n  gandr export\n  gandr dev\n\n'
               'The project contains its own build.goose selection and does not require a Gandr checkout.\n').encode()
staged = ARCHIVE.with_suffix('.zip.tmp')
with ZipFile(staged, 'w', compression=ZIP_DEFLATED) as archive:
    for relative in FILES: write_entry(archive, f'examples/apps/{name}/' + relative, (APP / relative).read_bytes())
    write_entry(archive, 'GANDR-SAMPLE-INSTRUCTIONS.txt', instruction)
    write_entry(archive, 'LICENSE-APACHE-2.0.txt', (ROOT / 'LICENSE').read_bytes())
if staged.stat().st_size > 1048576: raise SystemExit('sample archive exceeds the 1 MiB serving budget')
staged.replace(ARCHIVE)
with ZipFile(ARCHIVE) as archive:
    expected = [f'examples/apps/{name}/' + item for item in FILES]
    if archive.namelist() != expected + ['GANDR-SAMPLE-INSTRUCTIONS.txt', 'LICENSE-APACHE-2.0.txt']: raise SystemExit('filesystem-site archive names/order mismatch')
manifest = {'format': 1, 'name': 'gandr-filesystem-site-source', 'archive': str(ARCHIVE.relative_to(ROOT)), 'url': '/downloads/samples/filesystem-site-source.zip', 'bytes': ARCHIVE.stat().st_size, 'sha256': digest(ARCHIVE.read_bytes()), 'files': [{'path': f'examples/apps/{name}/' + item, 'sha256': digest((APP / item).read_bytes()), 'bytes': (APP / item).stat().st_size} for item in FILES], 'instructions': 'Extract as an independent project, then run gandr check, gandr build, and gandr dev'}
(OUT / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
template = (ROOT / 'website/host/sample_downloads.goose.in').read_text().replace('sample_downloads', 'filesystem_site_downloads').replace('todo-source', 'filesystem-site-source')
template = template.replace('@@ARCHIVE_PATH@@', str(ARCHIVE.relative_to(ROOT))).replace('@@ARCHIVE_HASH@@', manifest['sha256']).replace('@@MANIFEST_PATH@@', str((OUT / 'manifest.json').relative_to(ROOT))).replace('@@MANIFEST_HASH@@', digest((OUT / 'manifest.json').read_bytes()))
(OUT / 'filesystem_site_downloads.goose').write_text(template)
print(ARCHIVE)
