#!/usr/bin/env python3
from pathlib import Path
import subprocess,json
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/text-cli';OUT.mkdir(exist_ok=True);checks=[]
def compile(name,source,needle=None):
 path=OUT/(name+'.gsx');path.write_text(source);r=subprocess.run(['scripts/gsxc',str(path),'--namespace','text_cli','--out',str(OUT/name)],cwd=ROOT,capture_output=True,text=True);(OUT/(name+'.log')).write_text(r.stdout+r.stderr)
 if needle:assert r.returncode!=0 and needle in r.stderr,(name,r.stderr)
 else:assert r.returncode==0,(name,r.stderr)
 checks.append(name)
compile('owned-text','fn App(){signal name="Goose";signal bytes=name.len;return(<p>{bytes}</p>);}')
compile('text-props','fn Label(value:string){return(<p>{value}</p>);}fn App(){signal name="Goose";return(<Label value={name}/>);}')
compile('max-bytes','fn App(){signal text="'+'é'*128+'";return(<p>{text}</p>);}')
compile('too-many-bytes','fn App(){signal text="'+'é'*129+'";return(<p>{text}</p>);}','exceeds 256 UTF-8 bytes')
compile('conditional-too-many','fn App(){signal flag=true;signal text=flag?"'+'x'*257+'":"ok";return(<p>{text}</p>);}','exceeds 256 UTF-8 bytes')
compile('readonly-memo','fn App(){signal text="Goose";signal copy=text;return(<button onClick={()=>copy="bad"}>{copy}</button>);}','not a writable signal')
compile('no-concat','fn App(){signal text="Goose";signal joined=text+"!";return(<p>{joined}</p>);}','incompatible operands')
compile('length-name','fn App(){signal text="Goose";return(<p>{text.length}</p>);}','UTF-8 bytes')
for i,value in enumerate(['!','-','(',')','[',']','+','true']):
 compile('literal-'+str(i),'fn App(){signal text='+json.dumps(value)+';return(<p>{text}</p>);}')
compile('text-input','fn App(){signal text="";return(<input value={text} onInput={(event)=>text=event.currentTarget.value}/>);}')
compile('input-needs-string','fn App(){signal count=0;return(<input type="text" value={count}/>);}','value requires string')
compile('checkbox-not-text','fn App(){signal text="";return(<input type="checkbox" onInput={(event)=>text=event.currentTarget.value}/>);}','static text/search')
compile('wrong-event-member','fn App(){signal text="";return(<input onInput={(event)=>text=event.currentTarget.checked}/>);}','only expose value')
compile('textarea-body','fn App(){signal text="";return(<textarea value={text}>unrelated body</textarea>);}','cannot be combined')
compile('textarea-leading-lf','fn App(){signal text="\\nfirst";return(<textarea value={text}/>);}')
(OUT/'checks.json').write_text(json.dumps({'checks':checks,'count':len(checks),'fullSuiteRun':False},indent=2)+'\n');print(len(checks),'text compiler checks passed')
