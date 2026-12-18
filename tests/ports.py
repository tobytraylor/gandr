#!/usr/bin/env python3
"""Port configuration and additive registry-update safety checks."""
import copy
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile

root=Path(__file__).resolve().parents[1]
config=json.loads((root/'config/ports.json').read_text())
spec=importlib.util.spec_from_file_location('port_registration',root/'scripts/register-local-ports.py')
module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
checks=[]
def checked(name):
    checks.append(name); print('PASS',name,flush=True)

subprocess.run([sys.executable,str(root/'scripts/sync-ports.py'),'--check'],check=True)
ports=[port for group in ('development','tests','benchmarks') for port in config.get(group,{}).values()]
assert len(ports)==len(set(ports)) and all(5575<=p<=5599 for p in ports)
checked('native/generated and test configurations share unique ports inside the project block')

entry=module.reservation(config)
base={'schemaVersion':2,'reviewedAt':'2026-01-01','description':'preserve me','projects':[
    {'project':'other','path':'~/dev/other','reservedRange':{'start':5550,'end':5574},'ports':[],'note':'keep this'}]}
updated=copy.deepcopy(base);assert module.update(updated,entry);assert updated['projects'][0]==base['projects'][0]
assert not module.update(updated,entry) and len(updated['projects'])==2 and updated['description']=='preserve me'
checked('registry update preserves other projects and is idempotent without duplicate reservations')
legacy=copy.deepcopy(base)
legacy_entry=copy.deepcopy(entry);legacy_entry.update(project='goose',path='~/dev/goose')
legacy['projects'].append(legacy_entry);assert module.update(legacy,entry)
assert legacy['projects'][0]==base['projects'][0] and legacy['projects'][1]==entry
assert not module.update(legacy,entry)
checked('the original reservation migrates once to Gandr without changing unrelated projects')
for overlap in [
    {'project':'conflict','reservedRange':{'start':5590,'end':5614},'ports':[]},
    {'project':'individual','reservedRange':None,'ports':[{'port':5575}]},
]:
    conflict=copy.deepcopy(base);conflict['projects'].append(overlap);before=copy.deepcopy(conflict)
    try:module.update(conflict,entry)
    except AssertionError:pass
    else:raise AssertionError('Accepted a conflicting reservation')
    assert conflict==before
checked('overlapping blocks and individual ports reject the update before changing the inventory')

with tempfile.TemporaryDirectory() as folder:
    inventory=Path(folder)/'inventory.json';inventory.write_text(json.dumps(base,indent=2)+'\n')
    command=[sys.executable,str(root/'scripts/register-local-ports.py'),'--inventory',str(inventory)]
    before=inventory.read_text();subprocess.run(command,capture_output=True,text=True,check=True);assert inventory.read_text()==before
    subprocess.run([*command,'--apply'],capture_output=True,text=True,check=True)
    assert json.loads(inventory.read_text())['projects'][-1]==entry
    again=subprocess.run([*command,'--apply'],capture_output=True,text=True,check=True);assert 'already matches' in again.stdout
checked('registration CLI defaults to review-only and atomically applies an explicit temporary-file update')

(root/'build').mkdir(exist_ok=True)
(root/'build/port-config-checks.json').write_text(json.dumps({'checks':checks,'range':config['reservedRange']},indent=2)+'\n')
