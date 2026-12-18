#!/usr/bin/env python3
"""Focused source, sync, mount and inline-preview contract proof."""
from pathlib import Path
import hashlib,json,os,subprocess,tempfile
ROOT=Path(__file__).resolve().parents[1];OUT=ROOT/'build/standalone-docs';OUT.mkdir(parents=True,exist_ok=True)
env={**os.environ,'GANDR_TEST_RESULTS_DIR':'build','GOOSE_HOME':str(OUT/'goose-home')}
def run(*args,ok=True):
 r=subprocess.run(list(map(str,args)),cwd=ROOT,env=env,text=True,capture_output=True)
 assert (r.returncode==0) if ok else (r.returncode!=0),(args,r.stdout,r.stderr)
 return r
checks=[]
with tempfile.TemporaryDirectory(prefix='doc-proof-',dir=OUT) as raw:
 base=Path(raw);routes=base/'routes';routes.mkdir();docs=base/'docs';docs.mkdir();out=base/'route-plan';source=base/'source.gsx';empty=base/'empty.gsx';empty.write_text('// No additional components.\n')
 code='import std;\nfn main() { print("source is checked"); }\n'
 source.write_text('fn Source() {return <code class="language-goose">{'+json.dumps(code)+'}</code>;}\n')
 layout=base/'layout.gsx';layout.write_text('struct Meta {title:string}\nfn Layout(children:Children,page:Meta) {return <article><Title>{page.title}</Title>{children}</article>;}\n')
 page=docs/'index.md';page.write_text('---\ntitle: Guide\n---\n# Guide\n\n[Next](nested/(nested).md)\n\n<!-- gandr:example {"ref":"Source"} -->\n```goose\n'+code+'```\n<!-- /gandr:example -->\n')
 (docs/'nested').mkdir();(docs/'nested/(nested).md').write_text('---\ntitle: Next\n---\n# Next\n')
 run(ROOT/'scripts/gsroutes',routes,out,base/'public','--mount',docs,'/guide',layout)
 plan=json.loads((out/'plan.json').read_text());assert {r['path'] for r in plan['routes']}=={'/guide','/guide/nested'};assert all(r['layouts']==[str(layout)] for r in plan['routes']);checks.append('external Markdown tree retains URL and typed layout')
 def compile(ok=True):return run(ROOT/'scripts/gsxc',page,'--layout',layout,'--include',source,'--content-routes',out/'plan.json','--out',base/'compiled','--root','Page','--namespace','doc_proof',ok=ok)
 compile();harness=base/'compiled/native.goose';harness.write_text('import std;\nimport doc_proof;\nfn main(){let s=doc_proof::initial();var html:u8[>..]=[];doc_proof::html(html,s);assert(find(html,"href=\\"/guide/nested\\"")>=0);assert(find(html,"source is checked")>=0);print("normal Markdown source and rewritten link passed");}\n')
 run(ROOT/'scripts/goose','build','--debug','-o',base/'native',harness);run(base/'native');checks.append('native rendering uses readable fence bytes and mapped relative link')
 original=page.read_text();page.write_text(original.replace('source is checked','stale display'))
 broken=compile(False);assert 'documentation code differs' in broken.stderr and str(page) in broken.stderr
 check=run(ROOT/'scripts/gsdoc','sync',page,source,empty,'--check',ok=False);assert 'stale' in check.stderr
 run(ROOT/'scripts/gsdoc','sync',page,source,empty);assert page.read_text()==original;compile();checks.append('stale fences reject and explicit sync restores exact source while preserving prose')
 duplicate=run(ROOT/'scripts/gsroutes',routes,out,base/'public','--mount',docs,'/guide',layout,'--mount',docs,'/guide',layout,ok=False);assert 'duplicate URL' in duplicate.stderr;checks.append('mounted duplicate URLs reject')
 registry={'version':1,'files':['docs/learn/first-component.md','docs/contributing/documentation.md'],'inline':[],'snippets':[]};(base/'registry.json').write_text(json.dumps(registry))
 run('python3',ROOT/'scripts/test-doc-examples.py','--registry',base/'registry.json','--report',base/'report.json','--site-output',base/'published/snippets.gsx')
 report=json.loads((base/'report.json').read_text());assert report['passed']==2 and report['failed']==0
 pub=json.loads((base/'published/snippets.json').read_text());assert set(pub['previews'])=={'first-counter'};preview=Path(pub['previews']['first-counter']['file']);assert preview.is_file()
 plan=json.loads(Path(report['plan']).read_text());counter=next(c for c in plan['cases'] if c['id']=='first-counter');assert counter['file']=='docs/learn/first-component.md' and counter['preview'] is True and counter['body'] in preview.read_text();checks.append('doc-owned GSX and native stdout verify, with generated preview tied to original Markdown')
 # A removed example cannot leave an orphaned preview route in the next plan.
 registry['files']=['docs/contributing/documentation.md'];(base/'registry.json').write_text(json.dumps(registry));run('python3',ROOT/'scripts/test-doc-examples.py','--registry',base/'registry.json','--report',base/'report.json','--site-output',base/'published/snippets.gsx');assert not preview.exists();checks.append('removed inline previews are retired')
(OUT/'focused-report.json').write_text(json.dumps({'checks':checks,'fullSuiteRun':False},indent=2)+'\n');print(len(checks),'standalone documentation checks passed')
