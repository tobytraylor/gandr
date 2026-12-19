#!/usr/bin/env python3
"""Bounded ABI2 retirement proof; no listener or benchmark timing."""
from pathlib import Path
import argparse, json, shutil, subprocess
ROOT=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--module',type=Path,required=True);p.add_argument('--output',type=Path,default=ROOT/'build/b333-integration/retirement');args=p.parse_args()
out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
metadata=json.loads(args.module.read_text());identity=metadata['identity'];schema=metadata['schema'];library=Path(metadata['library'])
for i in range(24):shutil.copyfile(library,out/f'{i}.so')
source=ROOT/'tests/fixtures/native-modules/retirement.goose';binary=out/'proof'
with (out/'build.log').open('w') as log:subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(binary),str(source)],cwd=ROOT,stdout=log,stderr=subprocess.STDOUT,check=True)
run=subprocess.run([str(binary),str(out),identity,str(schema)],cwd=ROOT,text=True,capture_output=True)
(out/'stdout.log').write_text(run.stdout);(out/'stderr.log').write_text(run.stderr)
(out/'report.json').write_text(json.dumps({'passed':run.returncode==0,'generations':22,'capacity':16,'wrongSchemaRejected':run.returncode==0,'nativeExit':run.returncode},indent=2)+'\n')
assert run.returncode==0,run.stderr
print(run.stdout,end='')
