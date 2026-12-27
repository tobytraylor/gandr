#!/usr/bin/env python3
"""Build the matched SDK download assets and the website's fixed native handler."""
from pathlib import Path
import os
import argparse
import subprocess
import json
ROOT=Path(__file__).resolve().parents[2]

def build(bundle=None):
    if bundle is None:subprocess.run(['python3',str(ROOT/'scripts/package-tool-dist.py')],cwd=ROOT,check=True)
    base=os.environ.get('GANDR_RELEASE_BASE_URL','http://localhost:5575/downloads/sdk')
    subprocess.run(['python3',str(ROOT/'scripts/package-sdk-downloads.py'),'--base-url',base,*(['--bundle',str(bundle)] if bundle else [])],cwd=ROOT,check=True,stdout=subprocess.DEVNULL)
    output=ROOT/'build/sdk-downloads';data=json.loads((output/'manifest.json').read_text());version=data['version'];assets=data['assets']
    template=(ROOT/'website/host/sdk_downloads.goose.in').read_text()
    for label,url in [('INSTALLER','/downloads/sdk/install.sh'),('LATEST','/downloads/sdk/latest'),('SUMS',f'/downloads/sdk/{version}/SHA256SUMS'),('ARCHIVE',f'/downloads/sdk/{version}/gandr-linux-x86_64.tar.gz')]:
        item=assets[url];template=template.replace('@@'+label+'_PATH@@',item['file']).replace('@@'+label+'_HASH@@',item['sha256'])
    template=template.replace('@@VERSION@@',version);(output/'sdk_downloads.goose').write_text(template)
    print('SDK download handler:',version)
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--bundle',type=Path);args=parser.parse_args();build(args.bundle)
