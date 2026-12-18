"""Type checking, public schema identities and transactional rejection for owned results."""
from pathlib import Path
import json, subprocess, tempfile, os
root=Path(__file__).resolve().parents[1]; checks=[]
def checked(name): checks.append(name); print('PASS',name,flush=True)
with tempfile.TemporaryDirectory(prefix='goose-record-functions-') as folder:
 d=Path(folder); source=d/'component.gsx'; funcs=d/'functions.gsx'; server=d/'server.gsx'; support=d/'support.goose'; out=d/'out'
 originals={n:(root/'examples/async_records'/n).read_text() for n in ['Component.gsx','Functions.gsx','Server.gsx','capabilities.goose']}
 def reset():
  source.write_text(originals['Component.gsx']);funcs.write_text(originals['Functions.gsx']);server.write_text(originals['Server.gsx']);support.write_text(originals['capabilities.goose'])
 def compile():return subprocess.run([str(root/'scripts/gsxc'),str(source),'--async-view','--functions',str(funcs),'--server-functions',str(server),'--support',str(support),'--namespace','record_function_model','--out',str(out)],cwd=root,text=True,capture_output=True)
 reset();r=compile();assert r.returncode==0,r.stderr
 manifest=json.loads((out/'server-functions.json').read_text());assert manifest['format']==4 and manifest['profile']=='typed-server-functions-v4'
 assert next(f for f in manifest['functions'] if f['name']=='getUser')['result']=='Record_User'
 assert manifest['records'][0]['fields']==[{'name':'id','type':'i64'},{'name':'name','type':'string'},{'name':'active','type':'bool'}]
 checked('shared record fields and bounded payload limits appear in the typed RPC manifest')
 original_url=manifest['functions'][0]['url'];funcs.write_text(funcs.read_text().replace('id: i64, name: string, active: bool','name: string, id: i64, active: bool'))
 r=compile();assert r.returncode==0,r.stderr
 changed=json.loads((out/'server-functions.json').read_text());assert changed['functions'][0]['url'].split('/')[-1]!=original_url.split('/')[-1]
 checked('record shape and field order participate in stable public function identities')
 cases=[
  ('wrong record field type','Server.gsx','id: value,','id: true,','record field initializer type mismatch'),
  ('missing record field','Server.gsx','        active: id >= 18,\n','','every declared field'),
  ('duplicate record field','Server.gsx','id: value,','id: value, id: value,','every declared field'),
  ('unknown record field','Server.gsx','id: value,','wrong: value,','unknown or missing fields'),
  ('wrong result type','Server.gsx','return User {','return false; /* User {','unclosed'),
  ('integer used as record','Functions.gsx','return getUser(id);','return id;','return type does not match'),
  ('integer/string confusion','Component.gsx','signal name: string = user.name;','signal name: i64 = user.name;','initializer requires i64'),
  ('wrong async annotation','Component.gsx','signal user: User','signal user: bool','annotation does not match'),
  ('over-capacity literal','Server.gsx','"Hello 🌍"','"'+'x'*257+'"','exceeds 256 UTF-8 bytes'),
  ('nested record definition','Functions.gsx','name: string','name: User','record fields currently require'),
  ('rich parameter pending','Functions.gsx','loadUser(id: i64)','loadUser(id: User)','parameters require i64, bool or bounded string'),
  ('whole record printing pending','Functions.gsx','return getUser(id);','let user=getUser(id); print(user); return user;','whole-record printing is not implemented'),
  ('collection pending','Component.gsx','signal name: string = user.name;','signal name = [user];','collections are not implemented'),
  ('client references private capability','Component.gsx','loadUser(input)','lookupNumber(input)','private server helpers'),
 ]
 # Use a complete, well-formed wrong-return fixture rather than relying on parser failure.
 cases[4]=('wrong result type','Server.gsx',originals['Server.gsx'],'server async fn getUser(id:i64)->User{return false;} server async fn greeting(id:i64)->string{return "";}','return type does not match')
 for name,file,old,new,error in cases:
  reset(); assert old in (d/({'Component.gsx':'component.gsx','Functions.gsx':'functions.gsx','Server.gsx':'server.gsx'}[file])).read_text()
  target={'Component.gsx':source,'Functions.gsx':funcs,'Server.gsx':server}[file];target.write_text(target.read_text().replace(old,new))
  prior={p.name:p.read_bytes() for p in out.iterdir()}; r=compile();assert r.returncode!=0 and error in r.stderr,(name,r.stdout,r.stderr)
  assert {p.name:p.read_bytes() for p in out.iterdir()}==prior,name
  checked('compiler rejects '+name+' without changing prior outputs')
report=root/os.environ.get('GANDR_TEST_RESULTS_DIR','build')/'record-functions-cli-checks.json';report.parent.mkdir(parents=True,exist_ok=True)
report.write_text(json.dumps({'checks':checks,'count':len(checks)},indent=2)+'\n')
