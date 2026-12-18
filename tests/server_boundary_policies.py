#!/usr/bin/env python3
from pathlib import Path
import subprocess,json
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/server-boundary-policies';OUT.mkdir(parents=True,exist_ok=True)
source=(ROOT/'examples/server_boundaries/RevealServer.gsx').read_text();start=source.index('                <Loading');end=source.index('            </Reveal>');body=source[start:end];split=body.index('                <Loading',len('                <Loading'));first,second=body[:split],body[split:];reports=[]
for order,number in [('sequential','1'),('together','2'),('natural','3')]:
 for slot in [0,1]:
  if order=='sequential' and slot==0:continue
  name=order+'-'+str(slot);folder=OUT/name;folder.mkdir(exist_ok=True);entry=folder/'Profile.gsx';entry.write_text(source[:start]+(first+second if slot==0 else second+first)+source[end:]);entry.write_text(entry.read_text().replace('order="sequential"','order="'+order+'"'))
  subprocess.run(['python3','tests/server_boundaries.py','--profile','reveal','--entry',str(entry),'--out',str(folder),'--order',number,'--slot',str(slot)],cwd=ROOT,check=True)
  reports.append({'name':name,'directory':str(folder.relative_to(ROOT))})
(OUT/'checks.json').write_text(json.dumps({'reports':reports,'fullSuiteRun':False},indent=2)+'\n')
