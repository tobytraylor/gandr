"""Compiler/native checks for static component-authored document metadata."""
from html.parser import HTMLParser
import json
from pathlib import Path
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[1]
checks=[]
def check(name,condition=True):
    assert condition,name
    checks.append({'name':name,'passed':True})
    print('PASS head:',name)

class Tags(HTMLParser):
    def __init__(self,text):
        super().__init__(convert_charrefs=True)
        self.tags=[];self.text='';self.feed(text)
    def handle_starttag(self,tag,attrs):self.tags.append((tag,dict(attrs)))
    def handle_data(self,text):self.text+=text

with tempfile.TemporaryDirectory(prefix='head-fixture-',dir=ROOT/'build') as temp:
    directory=Path(temp);source=directory/'source.gsx';out=directory/'generated'
    def compile(text,ok=True):
        source.write_text(text)
        result=subprocess.run([str(ROOT/'scripts/gsxc'),str(source),'--root','Page','--namespace','head_model','--out',str(out)],cwd=ROOT,capture_output=True,text=True)
        assert (result.returncode==0)==ok,result.stdout+result.stderr
        return result
    title='Docs & </title><script>alert(1)</script>'
    description='A "quoted" value & <unsafe> 🪿'
    fixture='''fn DefaultTitle() { return (<Title>Default title</Title>); }
fn DefaultDescription() { return (<Meta name="description" content="Default description" />); }
fn Page() {
    signal count=0;
    return (<main><DefaultTitle /><DefaultDescription />
        <Title>{TITLE}</Title>
        <Meta name="description" content={DESCRIPTION} />
        <Meta property="og:title" content="old" />
        <Meta name="og:title" content="separate namespace" />
        <Meta property="og:title" content="final Open Graph title" />
        <p>{count}</p><button onClick={() => count++}>Next</button>
    </main>);
}'''.replace('TITLE',json.dumps(title)).replace('DESCRIPTION',json.dumps(description))
    compile(fixture)
    manifest=json.loads((out/'manifest.json').read_text())
    check('head declarations collected through shared components use the last title',manifest['head']['title']==title)
    metas=manifest['head']['meta']
    check('matching Meta identities override while name/property namespaces stay distinct',
          metas==[{'name':'description','content':description},
                  {'property':'og:title','content':'final Open Graph title'},
                  {'name':'og:title','content':'separate namespace'}])
    check('head declarations allocate no DOM nodes or reactive view bindings',
          len(manifest['fields'])==1 and len(manifest['bindings'])==1 and len(manifest['events'])==1)
    runner=directory/'main.goose'
    runner.write_text('''import std;
import os;
import head_model from "./generated";
fn main() {
    let argv=args(); var head:u8[>..]=[]; var body:u8[>..]=[];
    head_model::head(head); let state=head_model::initial(); head_model::html(body,state);
    assert(write_file(argv[1],head)); assert(write_file(argv[2],body));
}
''')
    binary=directory/'native'
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(binary),str(runner)],cwd=ROOT,check=True)
    subprocess.run([str(binary),str(directory/'head.html'),str(directory/'body.html')],cwd=ROOT,check=True)
    head=(directory/'head.html').read_text();body=(directory/'body.html').read_text()
    parsed=Tags(head)
    check('native head rendering escapes titles and metadata without executable markup',
          parsed.text==title and [t for t,_ in parsed.tags]==['title','meta','meta','meta'] and
          parsed.tags[1][1]['content']==description and '<script>' not in head)
    check('native body contains no Title/Meta elements or head content',
          not any(tag in ['title','meta','Title','Meta'] for tag,_ in Tags(body).tags) and
          title not in body and 'Default title' not in body and body.startswith('<main data-gs-node="0">'))
    original=json.loads((out/'manifest.json').read_text())['schema']
    compile(fixture.replace('final Open Graph title','updated title'))
    check('metadata source changes participate in compilation/state fingerprints',
          json.loads((out/'manifest.json').read_text())['schema']!=original)
    compile('fn Page() { return (<Title />); }')
    check('an explicit empty title is distinct from no title',json.loads((out/'manifest.json').read_text())['head']['title']=='')
    compile('fn Page() { return (<p>No head declarations</p>); }')
    check('ordinary components retain an empty head description',json.loads((out/'manifest.json').read_text())['head']=={'title':None,'meta':[]})

    for name,text,diagnostic in [
        ('reactive Title values reject unsupported semantics','fn Page() { signal n=0; return (<Title>{n}</Title>); }','literal strings'),
        ('reactive Meta attributes reject unsupported semantics','fn Page() { signal n=0; return (<Meta name="description" content={n} />); }','literal strings'),
        ('Title markup children are rejected','fn Page() { return (<Title><b>Bad</b></Title>); }','static text'),
        ('Title attributes reject unsupported behavior','fn Page() { return (<Title key="x">Bad</Title>); }','without attributes'),
        ('Meta children are rejected','fn Page() { return (<Meta name="description" content="x">Bad</Meta>); }','cannot have children'),
        ('Meta requires content','fn Page() { return (<Meta name="description" />); }','content string'),
        ('Meta rejects ambiguous identity attributes','fn Page() { return (<Meta name="description" property="og:title" content="x" />); }','exactly one'),
        ('Meta rejects unsupported attributes','fn Page() { return (<Meta name="description" content="x" key="y" />); }','only static name/property'),
        ('head component names cannot be silently shadowed','fn Title() { return (<p>Shadow</p>); } fn Page() { return (<Title />); }','reserved document-head'),
    ]:
        check(name,diagnostic in compile(text,False).stderr)

(ROOT/'results/head-checks.json').write_text(json.dumps({'checks':checks},indent=2)+'\n')
print(f'{len(checks)} head checks passed.')
