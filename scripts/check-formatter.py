#!/usr/bin/env python3
"""Check actual GSX formatter output, rejection, corpus and compiler equivalence."""
from pathlib import Path
import argparse, hashlib, json, os, re, subprocess, tempfile
root=Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--formatter',default='scripts/gsxfmt');parser.add_argument('--sanitize',action='store_true');args=parser.parse_args()
command=str((root/args.formatter).resolve());checks=[]
environment=dict(os.environ)
if args.sanitize:environment.update(ASAN_OPTIONS='detect_leaks=0:halt_on_error=1',UBSAN_OPTIONS='halt_on_error=1:print_stacktrace=1')
def run(source,*options):
 return subprocess.run([command,'-',*options],cwd=root,input=source if isinstance(source,bytes) else source.encode(),capture_output=True,env=environment)
def format_source(source,*options):
 r=run(source,*options);assert r.returncode==0,(r.stdout,r.stderr);return r.stdout
def checked(name):checks.append(name);print('PASS formatter:',name,flush=True)
compact='fn App(){signal count=0;return(<section><p>Hello {count}!</p><div><button onClick={()=>count++}>More</button></div></section>);}'
pretty=format_source(compact)
assert b'\n        <section>\n            <p>Hello {count}!</p>\n            <div>\n                <button onClick={() => count++}>More</button>\n            </div>\n        </section>\n' in pretty,pretty
assert format_source(pretty)==pretty;checked('compact nested markup gains JSX-style indentation and reaches a stable layout')
short_return='fn App() {\n    return\n    <p>{result}</p>\n    ;\n}\n'
expected='fn App() {\n    return <p>{result}</p>;\n}\n'
assert format_source(short_return)==format_source(expected)==expected.encode()
assert format_source(short_return.replace('\n','\r\n'))==expected.replace('\n','\r\n').encode()
long_return='fn App() {\n    return\n    <section><p>First</p><p>Second</p></section>\n    ;\n}\n'
value=format_source(long_return,'--print-width','40')
assert b'return\n' in value and format_source(value,'--print-width','40')==value,value
commented_return='fn App() {\n    return // explanatory comment\n    <p>{result}</p>;\n}\n'
value=format_source(commented_return)
assert b'return // explanatory comment\n' in value and format_source(value)==value,value
checked('short direct markup returns join the return and semicolon while longer and commented returns remain stable')
fragment='fn App(){return(<><p>First</p><><p>Second</p><p>Third</p></></>);}'
fragment_direct='fn App(){return <><p>First</p><p>Second</p></>;}'
fragment_split='fn App() {\n    return\n    <>\n        <p>First</p>\n        <p>Second</p>\n    </>\n    ;\n}\n'
fragment_expected=fragment_split.replace('return\n    <>', 'return <>').replace('</>\n    ;','</>;')
assert format_source(fragment_split)==format_source(fragment_expected)==fragment_expected.encode()
for source in [fragment, fragment_direct]:
 value=format_source(source)
 assert b'<>' in value and b'</>' in value and format_source(value)==value,value
 assert b'\n                <p>Second</p>' in value or b'\n        <p>First</p>' in value,value
checked('anonymous fragments preserve delimiters and indent nested/direct returns')
raw='''// spacing  in comments stays  \nfn App(){signal count=0;return(<p>Hello<strong>{count}</strong> world {"  <literal>\\n🦆  "}!</p>);}'''
value=format_source(raw).decode();assert '// spacing  in comments stays  ' in value and 'Hello<strong>{count}</strong> world ' in value and '"  <literal>\\n🦆  "' in value
checked('mixed inline content, comments, string escapes and Unicode stay intact')
wrapped='fn App(){return(<span>× 2 =\n    <strong>{doubled}</strong></span>);}'
value=format_source(wrapped)
assert b'<span>\xc3\x97 2 =\n            <strong>{doubled}</strong>\n        </span>' in value,value
assert format_source(value)==value
for options,indent,eol in [(('--indent-width','2'),b'  ',b'\n'),(('--tabs',),b'\t',b'\n'),((),b'    ',b'\r\n')]:
 source=wrapped.replace('\n','\r\n') if eol==b'\r\n' else wrapped
 value=format_source(source,*options)
 assert eol+indent*3+b'<strong>{doubled}</strong>'+eol+indent*2+b'</span>' in value,value
 assert format_source(value,*options)==value
checked('multiline mixed-content closing tags align with their opening tags using spaces, tabs and CRLF')
for tail in ['suffix',' suffix',' suffix ']:
 source='fn App(){return(<p>lead\n <strong>{count}</strong>'+tail+'</p>);}'
 value=format_source(source)
 assert format_source(value)==value
 if not tail.endswith(' '):assert tail.encode()+b'</p>' in value,value
 else:assert b' suffix\n        </p>' in value,value
value=format_source('fn App(){return(<p>lead\n <span>inner\n <strong>{count}</strong></span></p>);}')
assert b'\n            </span>\n        </p>' in value,value
checked('nested mixed-content closings align without changing significant trailing text or tight inline content')
label='fn App(){return(<label>Text <input\n type="text"\n value="Gandr"\n /></label>);}'
value=format_source(label)
assert b'<label>Text\n            <input\n' in value and format_source(value)==value,value
tight=format_source(label.replace('Text <', 'Text<'))
assert b'<label>Text<input\n' in tight and format_source(tight)==tight,tight
checked('multiline children start on the next line wherever existing text spacing permits')
width_tag='fn App(){return(<button aria-label="Increment the current count" disabled={count == 0} onClick={() => count++}>Increment</button>);}'
for options in [('--print-width','60'),('--print-width','60','--tabs'),('--print-width','60','--indent-width','2')]:
 value=format_source(width_tag,*options)
 assert b'<button\n' in value and all(len(line.expandtabs(2 if '--indent-width' in options else 4))<=60 for line in value.decode().splitlines()),value
 assert format_source(value,*options)==value
assert b'<button aria-label=' in format_source(width_tag,'--print-width','240')
checked('print width includes indentation and wraps attributes for narrow displays with stable custom indentation')
for options in [('--print-width','40'),('--print-width','40','--tabs'),('--print-width','40','--indent-width','2')]:
 for source in [
  'fn App(){return(<p\nclass="description"\n>Long text with one attribute remains readable.</p>);}',
  'fn App(){return(<p class="description">{message}</p>);}',
  'fn App(){return(<p hidden>Long child text does not split the opening tag.</p>);}',
  'fn App(){return(<Panel title="An indivisible long quoted attribute value" />);}',
 ]:
  value=format_source(source,*options)
  assert b'<p class="description">' in value or b'<p hidden>' in value or b'<Panel title=' in value,value
  assert format_source(value,*options)==value
checked('single attributes stay beside tag names regardless of child width or previous attribute line breaks')
for options,indent,eol in [((),b'    ',b'\n'),(('--indent-width','2'),b'  ',b'\n'),(('--tabs',),b'\t',b'\n'),((),b'    ',b'\r\n')]:
 source='fn App(){return(<p>\nText on its own line\nwith another line\n</p>);}'
 if eol==b'\r\n':source=source.replace('\n','\r\n')
 value=format_source(source,*options)
 assert eol+indent*3+b'Text on its own line'+eol+indent*3+b'with another line'+eol+indent*2+b'</p>' in value,value
 assert format_source(value,*options)==value
value=format_source('fn App(){return(<p class="description" role="note">{message}</p>);}','--print-width','40')
assert b'>{message}\n        </p>' in value,value
assert format_source(value,'--print-width','40')==value
checked('paragraph text is indented and multiline opening tags keep safe closing tags aligned')
for source in ['fn App(){let result = combine(firstArgument, secondArgument, thirdArgument, fourthArgument);return result;}', 'fn App(){let total = firstValue + secondValue + thirdValue + fourthValue + fifthValue;return total;}']:
 value=format_source(source,'--print-width','60')
 assert all(len(line)<=60 for line in value.decode().splitlines()),value
 assert format_source(value,'--print-width','60')==value
checked('long calls, statement blocks and binary continuations wrap at token-safe breaks')
literal='"'+'long literal '*12+'"'
value=format_source('fn App(){return(<p>{'+literal+'}</p>);}','--print-width','40')
assert literal.encode() in value and max(map(len,value.splitlines()))>40
for options in [('--print-width',),('--print-width','39'),('--print-width','241'),('--print-width','bad')]:
 r=run('fn App(){}',*options);assert r.returncode==2 and not r.stdout and b'--print-width requires 40..240' in r.stderr
checked('unbreakable literal bytes remain intact and invalid print-width options reject without output')
for literal in ['"""\n    example(<Code>);\n  keep me\n"""',"'\\\''",'"\\\"<not-a-tag>\\\""']:
 value=format_source('fn sample(){let text='+literal+'; return text;}').decode();assert literal in value,value
checked('raw multiline strings and quoted characters remain exact data')
opaque_style = '<style>.quoted { content: "</style>"; } /* </style> */ .escaped { content: "x\\</style>"; }</style>'
style_source = opaque_style + 'fn App(){return("<style>");}'
style_value = format_source(style_source)
assert style_value.startswith((opaque_style + '\n').encode()), style_value
assert b'return ("<style>");' in style_value, style_value
assert format_source(style_value) == style_value
trailing_style = '<style>\r\n.card { color: blue; }\r\n</style>'
trailing_value = format_source('fn App(){return(<p>Hi</p>);}' + trailing_style)
assert trailing_value.endswith(('\r\n' + trailing_style + '\r\n').encode()), trailing_value
assert format_source(trailing_value) == trailing_value
checked('top-level style blocks retain CSS strings, comments and escapes byte-for-byte while GSX around them formats')
value=format_source('/* outer /* nested */ comment */\nfn App(){signal x=-10;return(<button onClick={()=>{x--;x=-x;}}>X</button>);}')
assert b'/* outer /* nested */ comment */' in value and b'x = -10' in value and b'x = -x' in value
checked('nested comments and unary/postfix operators are preserved')
assert b'\n    <section>' in format_source(compact,'--indent-width','2')
assert b'\n\t\t<section>' in format_source(compact,'--tabs')
assert b'\r\n        <section>\r\n' in format_source(compact.replace(';',';\r\n',1))
checked('editor indentation settings and CRLF outside literals are respected')
value=format_source('fn App(){signal n=0;return(<button\nonClick={() => {\nn++;\nn--;\n}}\naria-label="literal text">Go</button>);}')
assert b'onClick={() => {' in value and b'aria-label="literal text"' in value;assert format_source(value)==value
checked('multiline attributes and callback bodies use stable nested indentation')
value=format_source('fn App(){return(<Loading fallback={<p role="status">Waiting</p>}><Panel /></Loading>);}')
assert b'<Loading fallback={\n            <p role="status">Waiting</p>\n        }>' in value,value
assert format_source(value)==value
checked('single markup-valued attributes keep their names inline and indent the nested value stably')
for name,source,message in [
 ('closing tag','fn App(){return(<p>Hi</div>);}','mismatched closing tag'),
 ('code delimiter','fn App(]{}','mismatched code delimiter'),
 ('open tag','fn App(){return(<p>Hi);}','unclosed GSX element'),
 ('quoted literal','fn App(){let x="unterminated;}','unterminated quoted literal'),
 ('block comment','/* unfinished','unterminated block comment'),
 ('raw literal','fn f(){let x="""unfinished;}','unterminated raw string'),
 ('invalid UTF-8',b'fn f(){\xff}','valid UTF-8'),
 ('input bound',b' '* (8*1024*1024+1),'exceeds 8 MiB'),
 ('style block','<style>.a{color:red}','unterminated style block'),
 ('nesting bound','('*300+')'*300,'nesting exceeds 256'),
]:
 r=run(source,'--stdin-filepath','bad.gsx');assert r.returncode==2 and not r.stdout and message in r.stderr.decode(),(name,r.returncode,r.stdout,r.stderr)
 checked('invalid '+name+' rejects with a diagnostic and no formatted output')
with tempfile.TemporaryDirectory(prefix='gsxfmt-',dir=root/'build') as temporary:
 d=Path(temporary);file=d/'file with spaces.gsx';file.write_text(compact)
 r=subprocess.run([command,'--check',str(file)],capture_output=True,env=environment);assert r.returncode==1 and file.read_text()==compact
 r=subprocess.run([command,str(file)],capture_output=True,env=environment);assert r.returncode==0 and file.read_bytes()==pretty
 before=file.stat().st_mtime_ns;r=subprocess.run([command,str(file)],capture_output=True,env=environment);assert r.returncode==0 and file.stat().st_mtime_ns==before
 r=subprocess.run([command,'--check',str(file)],capture_output=True,env=environment);assert r.returncode==0
 file.write_text('fn broken(){return(<p></b>);}')
 r=subprocess.run([command,str(file)],capture_output=True,env=environment);assert r.returncode==2 and file.read_text()=='fn broken(){return(<p></b>);}'
 checked('file/check modes support spaces, preserve rejected input and avoid rewriting unchanged files')
 corpus=[]
 for folder in ['website','src','examples','benchmarks']:
  for p in sorted((root/folder).rglob('*.gsx')):
   if any(part in ['build','node_modules','upstream'] for part in p.relative_to(root).parts):continue
   result=format_source(p.read_bytes(),'--stdin-filepath',str(p));assert format_source(result)==result
   corpus.append(str(p.relative_to(root)))
 checked(f'all {len(corpus)} authored project GSX files preserve tokens/text and format idempotently')
 source_hashes={}
 def canonical(path,data):
  text=data.decode();text=re.sub(r'const SCHEMA: u64 = 0x[a-f0-9]+;', 'const SCHEMA: u64 = SCHEMA;',text)
  text=re.sub(r'/_gsx/rpc/[a-f0-9]{16}/','/_gsx/rpc/SCHEMA/',text)
  if path.suffix=='.json':
   v=json.loads(text)
   for key in ['schema','sourceSha256']:v.pop(key,None)
   for dependency in v.get('dependencies',[]):
    if dependency['path'] in source_hashes:
     assert dependency['sha256'] in source_hashes[dependency['path']],dependency
     dependency['sha256']='FORMATTED_SOURCE'
   return v
  return text
 profiles=[('counter','examples/reactivity/Counter.gsx',[]),('landing-counter','website/snippets/Counter.gsx',['--root','Counter']),('keyed','examples/reactivity/examples/KeyedUsers.gsx',[]),('tooling','examples/formatting/Readable.gsx',[]),('async','examples/async/Booleans.gsx',['--async','--support','examples/async/capabilities.goose']),('loading','examples/async/Loading.gsx',['--async-view','--functions','examples/async/Parallel.gsx','--support','examples/async/signal-capabilities.goose','--support-namespace','async_signal_model_support'])]
 for name,source,options in profiles:
  first=d/(name+'-before');second=d/(name+'-after');src=d/(name+'.gsx');original=(root/source).read_bytes()
  formatted=format_source(original)
  source_hashes[str(src)]={hashlib.sha256(original).hexdigest(),hashlib.sha256(formatted).hexdigest()}
  src.write_bytes(original)
  cmd=[str(root/'scripts/gsxc'),str(src),'--namespace','formatter_model',*options]
  r=subprocess.run([*cmd,'--out',str(first)],cwd=root,capture_output=True);assert r.returncode==0,r.stderr
  src.write_bytes(formatted)
  r=subprocess.run([*cmd,'--out',str(second)],cwd=root,capture_output=True);assert r.returncode==0,r.stderr
  assert {p.name for p in first.iterdir()}=={p.name for p in second.iterdir()}
  for p in first.iterdir():assert canonical(p,p.read_bytes())==canonical(p,(second/p.name).read_bytes()),(name,p.name)
  checked(name+' compiler output is identical except source-derived schema fingerprints')
 # A shared/server profile proves that formatting each input preserves typed RPC identities/codecs.
 first=d/'server-before';second=d/'server-after';inputs={}
 for filename in ['Component.gsx','Functions.gsx','Server.gsx']:
  path=d/filename;original=(root/'examples/async_records'/filename).read_bytes();path.write_bytes(original);inputs[filename]=path
  source_hashes[str(path)]={hashlib.sha256(original).hexdigest(),hashlib.sha256(format_source(original)).hexdigest()}
 cmd=[str(root/'scripts/gsxc'),str(inputs['Component.gsx']),'--async-view','--functions',str(inputs['Functions.gsx']),'--server-functions',str(inputs['Server.gsx']),'--support','examples/async_records/capabilities.goose','--support-namespace','record_function_model_support','--namespace','formatter_model']
 for out,formatted in [(first,False),(second,True)]:
  if formatted:
   for path in inputs.values():path.write_bytes(format_source(path.read_bytes()))
  r=subprocess.run([*cmd,'--out',str(out)],cwd=root,capture_output=True);assert r.returncode==0,r.stderr
 for p in first.iterdir():assert canonical(p,p.read_bytes())==canonical(p,(second/p.name).read_bytes()),p.name
 checked('shared async record/string and server RPC code stays equivalent across all formatted inputs')
report={'checks':checks,'count':len(checks),'corpus':corpus,'sanitizers':['address','undefined'] if args.sanitize else [],'leakSanitizer':'disabled; no leak-free claim' if args.sanitize else None,'sourcesSha256':{str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in [root/'packages/formatting/formatter.goose',root/'tools/format.goose',root/'scripts/gsxfmt']}}
report_dir=Path(os.environ.get('GANDR_FORMATTER_RESULTS_DIR',str(root/'build/formatter-review')));report_dir.mkdir(parents=True,exist_ok=True)
(report_dir/('formatter-sanitizer-checks.json' if args.sanitize else 'formatter-checks.json')).write_text(json.dumps(report,indent=2)+'\n');print(len(checks),'formatter checks passed')
