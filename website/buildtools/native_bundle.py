"""Package the website built by the standard Gandr source-project workflow."""
from pathlib import Path
import hashlib
import json
import platform
import shutil
import tempfile


def package(root, output, metadata):
    project = root/'build/website-source'
    out = (root/output).absolute()
    if out.is_symlink() or any(p.is_symlink() for p in out.parents):
        raise ValueError('Distribution output cannot traverse symlinks')
    out = out.resolve()
    if not out.is_relative_to(root/'build') or out in {root/'build', project} or out.is_relative_to(project) or project.is_relative_to(out):
        raise ValueError('Distribution output must be separate from its source project under build/')
    if out.exists():
        prior = json.loads((out/'manifest.json').read_text())
        if prior.get('name')!='gandr-native-site' or prior.get('format')!=1:
            raise ValueError('Refusing to replace an unrecognized distribution')
    files = json.loads((project/'.producer-files.json').read_text())['files']
    native = project/'build/gandr/native'
    if metadata.get('native')!=str(native.relative_to(root)) or native.read_bytes()[:4]!=b'\x7fELF':
        raise ValueError('Successful standard native build is required')
    native_hash=hashlib.sha256(native.read_bytes()).hexdigest()
    if native_hash!=metadata['nativeSha256'] or (project/'source-generation').read_text()!=metadata['generation']+'\n':
        raise ValueError('Website build changed; rebuild before packaging')
    temporary = Path(tempfile.mkdtemp(prefix='gandr-dist-',dir=root/'build'))
    def copy(source, relative, expected=None):
        if source.is_symlink() or Path(relative).is_absolute() or '..' in Path(relative).parts:
            raise ValueError('Unsafe distribution input')
        data = source.read_bytes()
        if expected and hashlib.sha256(data).hexdigest()!=expected:
            raise ValueError('Website input changed since export: '+relative)
        target = temporary/relative
        target.parent.mkdir(parents=True,exist_ok=True)
        target.write_bytes(data)
    try:
        # This is a website application bundle, not the developer SDK. Include
        # its exact source snapshot as well as fixed, selected runtime assets.
        for name, expected in sorted(files.items()):
            copy(project/name, name, expected)
        for source in sorted((project/'build/gandr/public').rglob('*')):
            if source.is_file():copy(source,source.relative_to(project).as_posix())
        copy(native,'reactor')
        (temporary/'reactor').chmod(0o755)
        (temporary/'run').write_text('#!/bin/sh\nset -eu\nbundle_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)\ncd "$bundle_dir"\nexec "$bundle_dir/reactor" "$@"\n')
        (temporary/'run').chmod(0o755)
        hashes = {p.relative_to(temporary).as_posix():hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(temporary.rglob('*')) if p.is_file()}
        manifest = {'format':1,'name':'gandr-native-site','platform':platform.platform(),
                    'source':str(native.relative_to(root)),'sourceSha256':hashes['reactor'],
                    'workingDirectory':'bundle root (run wrapper sets this automatically)',
                    'launch':'./run [port [capacity]]','files':hashes,
                    'hostDependencies':['libuv','SQLite','libc and libm'],
                    'licenses':['LICENSE','NOTICE','build/public/vendor/LICENSE'],
                    'compiler':'normal gandr build','sourceGeneration':metadata['generation']}
        (temporary/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
        if hashlib.sha256(native.read_bytes()).hexdigest()!=native_hash or (project/'source-generation').read_text()!=metadata['generation']+'\n':
            raise ValueError('Website build changed during packaging')
        if out.exists():shutil.rmtree(out)
        temporary.rename(out)
        print('Packaged',len(hashes)+1,'website files into',out)
    finally:
        if temporary.exists():shutil.rmtree(temporary)
