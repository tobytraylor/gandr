#!/usr/bin/env python3
"""Static Markdown/template integration checks against Goose compiler outputs."""
from pathlib import Path
import json, os, subprocess, tempfile, re
ROOT=Path(__file__).resolve().parents[1]
checks=[]
def check(name,condition=True):
    assert condition,name
    checks.append({'name':name,'passed':True});print('PASS content:',name,flush=True)
def run(args,ok=True):
    r=subprocess.run(args,cwd=ROOT,capture_output=True,text=True)
    assert (r.returncode==0)==ok,r.stdout+r.stderr
    return r
with tempfile.TemporaryDirectory(prefix='content-fixture-',dir=ROOT/'build') as directory:
    d=Path(directory); routes=d/'routes';routes.mkdir();public=d/'public';out=d/'out';shared=d/'shared.gsx'
    shared.write_text('fn Navigation() { return (<nav>Shared navigation</nav>); }\nfn CheckedCode() { return (<code>{"checked source"}</code>); }\n')
    template='struct Meta { title:string, description:string }\nfn Layout(children:Children,page:Meta) { return (<main><Title>{page.title}</Title><Meta name="description" content={page.description}/><Navigation/><h1>{page.title}</h1>{children}</main>); }\n'
    layout=routes/'docs.gsx';layout.write_text(template); folder=routes/'docs';folder.mkdir();md=folder/'(overview).md'
    initial='---\ntitle: "A & <safe>"\ndescription: "A description"\n---\n\n## Introduction\n\nBody with **bold**, *emphasis*, `inline`, [guide](/learn) and <script>alert(1)</script>.\n\n- First\n- Second\n\n```goose\nfn main() { print("hello"); }\n```\n'
    initial += '\n:::example CheckedCode\n'
    md.write_text(initial)
    def compile(ok=True):
        return run([os.environ.get('GANDR_CONTENT_COMPILER',str(ROOT/'scripts/gsxc')),str(md),'--layout',str(layout),'--include',str(shared),'--root','Page','--namespace','content_fixture','--out',str(out)],ok)
    def render():
        main=d/'render.goose';main.write_text('import std;\nimport content_fixture from "'+str(out)+'";\nfn main() { var body:u8[>..]=[]; let state=content_fixture::initial(); content_fixture::head(body);content_fixture::html(body,state); print(body); }\n')
        run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(d/'render'),str(main)])
        return run([str(d/'render')]).stdout
    compile();body=render()
    check('Markdown is compiled through a typed GSX layout and the ordinary native renderer','Shared navigation' in body and 'A &amp; &lt;safe&gt;' in body)
    check('validated frontmatter supplies head title and description', '<title>A &amp; &lt;safe&gt;</title>' in body and 'content="A description"' in body)
    check('Markdown headings, lists, emphasis, links and inline code render semantically',all(re.search(x,body) for x in [r'id="introduction"',r'<ul\b',r'<li\b',r'<strong\b',r'<em\b',r'href="/learn"',r'<code\b']))
    check('raw HTML and code are escaped, and fenced Goose receives syntax highlighting','<script>' not in body and '&lt;script&gt;' in body and 'syntax-keyword' in body and re.search(r'<pre[^>]*><code[^>]*>.*checked source',body,re.S))
    manifest=json.loads((out/'manifest.json').read_text());check('static content introduces no state fields, events or effects',not manifest['fields'] and not manifest['events'] and not manifest['effects'])
    base_shared=shared.read_text()
    shared.write_text(base_shared+'fn CheckedPlayer(){signal open=false;return(<div data-example-player="CheckedCode"><button onClick={()=>open=!open}>Preview</button><pre><CheckedCode/></pre><p class={open ? "open" : "is-hidden"}>Preview</p></div>); }\n')
    md.write_text(initial+'\n:::example CheckedPlayer\n');compile();body=render();player_manifest=json.loads((out/'manifest.json').read_text())
    check('source-backed Player embeds ordinary GSX state/events without a pre wrapper',len(player_manifest['fields'])==1 and len(player_manifest['events'])==1 and 'data-example-player="CheckedCode"' in body)
    for marker,label in [('MissingCode','missing source'),('Navigation','non-code source')]:
        shared.write_text(base_shared+'fn InvalidPlayer(){return(<div data-example-player="'+marker+'">Bad</div>);}')
        md.write_text(initial+'\n:::example InvalidPlayer\n');r=compile(False);check('Player rejects '+label,'code-display component' in r.stderr)
    shared.write_text(base_shared);md.write_text(initial)
    cases=[('missing required field',initial.replace('title: "A & <safe>"\n',''),'missing required frontmatter field title'),('wrong scalar type',initial.replace('title: "A & <safe>"','title: 42'),'requires string'),('duplicate field',initial.replace('---\n\n##','title: duplicate\n---\n\n##'),'duplicate frontmatter'),('unknown field',initial.replace('---\n\n##','extra: unexpected\n---\n\n##'),'unknown frontmatter'),('missing block','Body only','requires --- frontmatter'),('unterminated block','---\ntitle: hi','unterminated Markdown frontmatter'),('unclosed fence',initial+'\n```gsx\n','unterminated Markdown code fence'),('unsafe URL',initial+'\n[bad](javascript:alert)\n','href requires'),('unknown source component',initial+'\n:::example MissingComponent\n','included source-backed component'),('non-code example component',initial+'\n:::example Navigation\n','code-display component'),('duplicate heading anchors',initial+'\n## Introduction\n','duplicate generated heading anchor')]
    for name,source,diagnostic in cases:
        md.write_text(source);r=compile(False);check(name+' fails with a useful diagnostic',diagnostic in r.stderr and str(md) in r.stderr)
    md.write_text(initial)
    for name,source in [('dropped slot',template.replace('{children}','')),('duplicated slot',template.replace('{children}','{children}{children}')),('undeclared metadata',template.replace('{page.title}</h1>','{page.missing}</h1>'))]:
        layout.write_text(source);r=compile(False);check(name+' is rejected', ('exactly once' if 'slot' in name else 'undeclared frontmatter') in r.stderr)
    layout.write_text(template)
    # Nested layout composition and all inherited template dependencies.
    inner=folder/'nested.gsx';inner.write_text(template.replace('<main>','<article>').replace('</main>','</article>').replace('<Navigation/>',''))
    (folder/'nested').mkdir();nested=folder/'nested/(nested).md';nested.write_text(initial)
    def build(ok=True):
        return run(['python3',str(ROOT/'scripts/build-site.py'),'--routes',str(routes),'--shared',str(shared),'--out',str(out/'routes'),'--public',str(public)],ok)
    build();plan=json.loads((out/'routes/plan.json').read_text())['routes']
    check('named Markdown indexes and nested layouts discover stable route URLs',[r['path'] for r in plan]==['/learn','/learn/nested'])
    check('layout chain records authored outer-to-inner provenance',len(plan[1]['layouts'])==2 and plan[1]['layouts']==[str(layout),str(inner)])
    report=json.loads((out/'routes/build-report.json').read_text());check('first build compiles both content pages',report['built']==['/learn','/learn/nested'])
    build();report=json.loads((out/'routes/build-report.json').read_text());check('unchanged Markdown/template builds reuse verified outputs',report['built']==[])
    md.write_text(initial+'\nChanged only this page.\n');build();report=json.loads((out/'routes/build-report.json').read_text());check('editing Markdown rebuilds its page only',report['built']==['/learn'])
    inner.write_text(inner.read_text().replace('<article>','<article class="nested">'));build();report=json.loads((out/'routes/build-report.json').read_text());check('editing a nested template rebuilds only its dependent subtree',report['built']==['/learn/nested'])
    layout.write_text(template.replace('<main>','<main class="outer">'));build();report=json.loads((out/'routes/build-report.json').read_text());check('editing an ancestor template rebuilds all dependent pages',report['built']==['/learn','/learn/nested'])
    collision=folder/'index.md';collision.write_text(initial);r=build(False);check('duplicate named/ordinary index URLs are rejected','duplicate URL' in r.stderr);collision.unlink()
    gsx=folder/'unsupported.gsx';gsx.write_text('fn Page(){ return (<p>Unimplemented mixed layout</p>); }');r=build(False);check('metadata-only layouts reject GSX leaves with a frontmatter contract diagnostic','metadata page parameters require a Markdown leaf' in r.stderr);gsx.unlink()
    # Read the actual emitted snapshot through compiled Goose, not just plan labels.
    main=d/'snapshot.goose';main.write_text('import std;\nimport routes from "'+str(out/'routes')+'";\nfn main(){let id=page_routes::find("/learn");print(page_routes::source_file(id,0));print(page_routes::source_bytes(id,0));print(page_routes::source_bytes(id,1));}\n')
    run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(d/'snapshot'),str(main)])
    snapshot=run([str(d/'snapshot')]).stdout
    check('compiled route sources preserve exact Markdown and template text',md.read_text() in snapshot and layout.read_text() in snapshot)
    md.write_text('changed after build');check('source snapshot remains tied to its compiled build',run([str(d/'snapshot')]).stdout==snapshot)
Path(os.environ.get('GANDR_CONTENT_REPORT',str(ROOT/'build/content-checks.json'))).write_text(json.dumps({'checks':checks,'passed':len(checks)},indent=2)+'\n')
print(len(checks),'content checks passed')
