// Use VS Code's actual TextMate/Oniguruma engine, never JS-regex approximations.
import assert from 'node:assert/strict';
import {readFileSync,readdirSync,existsSync,writeFileSync,mkdirSync} from 'node:fs';
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import os from 'node:os';

const base=path.dirname(fileURLToPath(import.meta.url)),root=path.resolve(base,'../..');
let require=createRequire(import.meta.url);
let engine;
try { engine=require.resolve('vscode-textmate'); }
catch {
  const servers=path.join(os.homedir(),'.vscode-server/bin');
  const candidates=[process.env.VSCODE_SERVER_PATH,...(existsSync(servers)?readdirSync(servers).map(d=>path.join(servers,d)):[])].filter(Boolean);
  const server=candidates.find(d=>existsSync(path.join(d,'node_modules/vscode-textmate/package.json'))&&existsSync(path.join(d,'node_modules/vscode-oniguruma/package.json')));
  if(!server)throw Error('Run npm install in editors/vscode, or set VSCODE_SERVER_PATH to an installed VS Code server.');
  require=createRequire(path.join(server,'package.json'));engine=require.resolve('vscode-textmate');
}
const {Registry,parseRawGrammar,INITIAL}=require('vscode-textmate');
const {loadWASM,OnigScanner,OnigString}=require('vscode-oniguruma');
const wasm=readFileSync(path.join(path.dirname(require.resolve('vscode-oniguruma/package.json')),'release/onig.wasm'));
await loadWASM(wasm.buffer.slice(wasm.byteOffset,wasm.byteOffset+wasm.byteLength));
const pkg=JSON.parse(readFileSync(path.join(base,'package.json')));
const files=new Map(pkg.contributes.grammars.map(g=>[g.scopeName,g.path]));
const registry=new Registry({
  onigLib:Promise.resolve({createOnigScanner:rules=>new OnigScanner(rules),createOnigString:text=>new OnigString(text)}),
  loadGrammar:async scope=>{
    if(scope==='text.html.markdown')return {scopeName:scope,patterns:[{name:'markup.fenced_code.block.markdown',begin:'^(`{3,}|~{3,}).*$',end:'^\\1[ \\t]*$'}]};
    const file=files.get(scope);return file?parseRawGrammar(readFileSync(path.join(base,file),'utf8'),file):null;
  },
  getInjections:scope=>scope==='text.html.markdown'?['markdown.goose-gsx.codeblock']:[],
});
const grammars={};for(const scope of ['source.goose','source.gsx','text.html.markdown'])grammars[scope]=await registry.loadGrammar(scope);
const checks=[];let corpusFiles=0;
function check(name,body){body();checks.push({name,passed:true});console.log('PASS editor:',name);}
function tokenize(text,scope){
  let stack=INITIAL,offset=0;const tokens=[];
  for(const line of text.split('\n')){
    const result=grammars[scope].tokenizeLine(line,stack,200);assert(!result.stoppedEarly,'Tokenization budget exceeded');stack=result.ruleStack;
    for(const token of result.tokens)tokens.push({...token,start:offset+token.startIndex,end:offset+token.endIndex});
    offset+=line.length+1;
  }
  return {text,tokens,stack};
}
function scopes(doc,needle,occurrence=0){
  let offset=-1;for(let n=0;n<=occurrence;n++)offset=doc.text.indexOf(needle,offset+1);
  assert(offset>=0,needle);return doc.tokens.find(t=>t.start<=offset&&t.end>offset)?.scopes??[];
}
function has(doc,needle,scope,occurrence=0){assert(scopes(doc,needle,occurrence).some(s=>s===scope||s.startsWith(scope+'.')),JSON.stringify({needle,expected:scope,actual:scopes(doc,needle,occurrence)}));}
function lacks(doc,needle,prefix,occurrence=0){assert(!scopes(doc,needle,occurrence).some(s=>s.startsWith(prefix)),JSON.stringify({needle,unexpected:prefix,actual:scopes(doc,needle,occurrence)}));}

check('extension associates GSX/Goose files with GSX-only formatting activation and no language server',()=>{
  assert.equal(pkg.main,'./extension.cjs');assert(!pkg.browser);assert.deepEqual(pkg.activationEvents,['onLanguage:gsx']);
  assert(pkg.contributes.languages.find(l=>l.id==='gsx').extensions.includes('.gsx'));
  assert(pkg.contributes.languages.find(l=>l.id==='goose').extensions.includes('.goose'));
  const config=JSON.parse(readFileSync(path.join(base,'language-configuration.json')));
  assert.equal(config.comments.lineComment,'//');assert.deepEqual(config.brackets,[['{','}'],['[',']'],['(',')']]);
  for(const regex of [config.wordPattern,...Object.values(config.indentationRules),...Object.values(config.folding.markers)])new RegExp(regex);
});
check('signals, effects, bare reads, types and Goose trailing callbacks use standard theme scopes',()=>{
  const d=tokenize('fn Counter(start:i64) {\n signal count = 2;\n signal doubled = count * 2;\n effect(doubled) { value => print(value); }\n}', 'source.gsx');
  has(d,'fn','storage.type.function');has(d,'Counter','entity.name.function');has(d,'i64','storage.type.primitive');has(d,'signal','storage.type.signal');
  has(d,'2','constant.numeric');has(d,'count *','variable.other');has(d,'effect','support.function.reactive');has(d,'print','entity.name.function');
});
check('server function location and async declarations retain ordinary function scopes',()=>{
  const d=tokenize('server async fn getScore(id:i64) -> i64 { return id; }','source.gsx');
  has(d,'server','storage.modifier');has(d,'async','storage.modifier');has(d,'getScore','entity.name.function');
});
check('comments nest and protect apparent keywords/tags across lines',()=>{
  const d=tokenize('/* outer\n /* <Card> signal */\n still comment */\nsignal count = 0; // fn Fake() <main>','source.gsx');
  has(d,'<Card>','comment.block');has(d,'still comment','comment.block');has(d,'signal count','storage.type.signal');has(d,'fn Fake','comment.line');
});
check('escaped strings, characters and raw multiline Goose strings preserve lexical boundaries',()=>{
  const d=tokenize('let quote = "a \\"signal\\" <main>";\nlet raw = """\n signal \\n <Card />\n """;\nlet byte = \'x\';\nlet done = true;', 'source.goose');
  has(d,'signal','string.quoted.double');has(d,'\\"signal','constant.character.escape');has(d,'<Card','string.quoted.triple');
  lacks(d,'\\n <Card','constant.character.escape');has(d,"'x'",'string.quoted.single');has(d,'true','constant.language');
});
const jsx='fn Page() {\n return (<main title="signal">\n  Plain signal return 123\n  <Counter start={count + 1} />\n  After child: signal return\n  <button onClick={() => { count++; }}>\n    {ready ? <Badge label="go" /> : <b>empty</b>}\n    More text: effect let\n  </button>\n </main>);\n signal after = 4;\n}';
check('GSX distinguishes intrinsic tags, components, attributes and embedded expressions',()=>{
  const d=tokenize(jsx,'source.gsx');
  has(d,'main title','entity.name.tag');has(d,'Counter','entity.name.type.component');has(d,'start=','entity.other.attribute-name');
  has(d,'count +','meta.embedded.expression');has(d,'1}','constant.numeric');has(d,'onClick','entity.other.attribute-name');has(d,'count++','variable.other');
});
check('self-closing children and nested GSX do not leak code highlighting into parent text',()=>{
  const d=tokenize(jsx,'source.gsx');
  has(d,'Plain signal','text.html');has(d,'After child','text.html');lacks(d,'signal return','storage.type',1);
  has(d,'Badge','entity.name.type.component');has(d,'empty','text.html');has(d,'effect let','text.html');
  has(d,'signal after','storage.type.signal');assert(d.stack.equals(INITIAL)||d.stack.depth===1);
});
check('multiline attributes, quoted delimiters and fragments return to the correct context',()=>{
  const d=tokenize('return (<>\n <Card\n  label="a > b"\n  value={n < limit ? n : 0}\n />\n return from text\n</>);\nlet tail = false;', 'source.gsx');
  has(d,'label=','entity.other.attribute-name');has(d,'> b','string.quoted');has(d,'limit','meta.embedded.expression');has(d,'return from text','text.html');has(d,'false','constant.language');
});
check('native generics and ordinary comparisons remain code, not markup',()=>{
  const native=tokenize('fn output<T>(value:T) { let ok = a<b && x > y; }','source.goose');
  lacks(native,'<T>','meta.element');has(native,'<b','keyword.operator');
  const gsx=tokenize('let a = count<limit; let b = count < limit; return (<p>okay</p>);','source.gsx');
  lacks(gsx,'<limit','meta.element');has(gsx,'p>okay','entity.name.tag');
});
check('Markdown GSX/Goose fences use embedded grammars while surrounding prose stays Markdown',()=>{
  const d=tokenize('Plain signal\n```gsx\nsignal count = 0;\nreturn (<Card />);\n```\nProse signal\n~~~goose\nfn main() {}\n~~~~\nAfterward signal','text.html.markdown');
  has(d,'signal count','storage.type.signal');has(d,'Card','entity.name.type.component');has(d,'main()','entity.name.function');
  lacks(d,'Plain signal','source.gsx');lacks(d,'Prose signal','source.gsx');lacks(d,'Afterward signal','source.goose');
});
check('Markdown aliases and longer matching fences protect nested shorter fences',()=>{
  const d=tokenize('````g+\nsignal before = 1;\n```\nsignal inside = 2;\n`````\nPlain after\n```gandr\nsignal alias = 3;\n```','text.html.markdown');
  has(d,'signal before','storage.type.signal');has(d,'signal inside','storage.type.signal');has(d,'signal alias','storage.type.signal');lacks(d,'Plain after','source.gsx');
});
check('unknown Markdown languages are not interpreted as Goose',()=>{
  const d=tokenize('```javascript\nlet signal = 1;\n```','text.html.markdown');lacks(d,'signal','source.gsx');lacks(d,'signal','source.goose');
});
check('actual website GSX and compiler/runtime Goose tokenize completely within budget',()=>{
  const files=[];
  function walk(directory){for(const e of readdirSync(directory,{withFileTypes:true})){const f=path.join(directory,e.name);if(e.isDirectory())walk(f);else if(/\.(gsx|goose)$/.test(e.name))files.push(f);}}
  for(const dir of ['website','packages/compiler','packages/formatting','packages/highlight','packages/routing','packages/runtime/tasks','packages/runtime/streams','packages/runtime/output'])walk(path.join(root,dir));
  for(const file of files){const d=tokenize(readFileSync(file,'utf8'),file.endsWith('.gsx')?'source.gsx':'source.goose');assert.equal(d.stack.depth,1,'Unclosed grammar region: '+path.relative(root,file));}
  corpusFiles=files.length;
});
const reportDirectory=process.env.GANDR_TEST_RESULTS_DIR||path.join(root,'build');mkdirSync(reportDirectory,{recursive:true});
writeFileSync(path.join(reportDirectory,'editor-highlighting-checks.json'),JSON.stringify({engine:require('vscode-textmate/package.json').version,corpusFiles,checks},null,2)+'\n');
console.log(`${checks.length} editor highlighting checks passed (${corpusFiles} corpus files).`);
