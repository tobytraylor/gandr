#!/usr/bin/env python3
"""Contributor-only deterministic SDK archives and website download metadata."""
from pathlib import Path
import argparse
import gzip
import hashlib
import io
import json
import re
import tarfile

ROOT=Path(__file__).resolve().parents[1]

def package(bundle:Path,output:Path,base:str) -> dict:
    version=(bundle/'VERSION').read_text().strip()
    if not re.fullmatch(r'[0-9][A-Za-z0-9.-]{0,95}',version) or '..' in version: raise ValueError('invalid SDK version')
    manifest=json.loads((bundle/'manifest.json').read_text())
    names=set(manifest['files'])|{'manifest.json'}
    actual={p.relative_to(bundle).as_posix() for p in bundle.rglob('*') if p.is_file()}
    if names!=actual:raise ValueError('SDK archive file inventory differs from manifest')
    for name,item in manifest['files'].items():
        p=bundle/name
        if p.is_symlink() or not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest()!=item['sha256']:raise ValueError('SDK input differs from manifest: '+name)
    stream=io.BytesIO()
    with gzip.GzipFile(fileobj=stream,mode='wb',mtime=0,filename='') as compressed:
        with tarfile.open(fileobj=compressed,mode='w',format=tarfile.PAX_FORMAT) as archive:
            for name in sorted(names):
                p=bundle/name
                if name.startswith('/') or any(part in ('..','.') for part in Path(name).parts) or any(ord(c)<32 for c in name):raise ValueError('unsafe SDK path')
                info=tarfile.TarInfo('sdk/'+name);data=p.read_bytes();info.size=len(data);info.mode=0o755 if p.stat().st_mode&0o111 else 0o644;info.mtime=0;info.uid=info.gid=0;archive.addfile(info,io.BytesIO(data))
    data=stream.getvalue();digest=hashlib.sha256(data).hexdigest();release=output/version;release.mkdir(parents=True,exist_ok=True);target=release/'gandr-linux-x86_64.tar.gz'
    if target.exists() and target.read_bytes()!=data:raise ValueError('immutable SDK version already has different archive bytes')
    target.write_bytes(data);(release/'SHA256SUMS').write_text(digest+'  '+target.name+'\n')
    output.mkdir(parents=True,exist_ok=True);(output/'latest').write_text(version+'\n')
    installer=(ROOT/'scripts/install.sh').read_text().replace('__GANDR_DISTRIBUTION_URL__',base,1)
    (output/'install.sh').write_text(installer)
    assets={}
    for p in [output/'install.sh',output/'latest',release/'SHA256SUMS',target]:
        name=p.relative_to(output).as_posix();assets['/downloads/sdk/'+name]={'file':str(p.relative_to(ROOT)) if p.is_relative_to(ROOT) else str(p),'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()}
    report={'format':1,'version':version,'platform':'linux-x86_64','baseUrl':base,'publicRelease':False,'assets':assets}
    (output/'manifest.json').write_text(json.dumps(report,indent=2)+'\n');return report

def main():
    p=argparse.ArgumentParser();p.add_argument('--bundle',type=Path,default=ROOT/'build/tool-dist');p.add_argument('--output',type=Path,default=ROOT/'build/sdk-downloads');p.add_argument('--base-url',default='http://localhost:5575/downloads/sdk');args=p.parse_args()
    if not (args.base_url.startswith('https://') or args.base_url.startswith('http://localhost:') or args.base_url.startswith('http://127.0.0.1:') or args.base_url.startswith('file:///')) or any(c in args.base_url for c in '\n\r"`$\\'):raise SystemExit('invalid distribution base URL')
    print(json.dumps(package(args.bundle.resolve(),args.output.resolve(),args.base_url)))
if __name__=='__main__':main()
