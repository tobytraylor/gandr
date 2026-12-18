import assert from 'node:assert/strict';
import {readFileSync, writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root=new URL('../',import.meta.url);
const expected='<main data-gs-node="0" title="&lt;&amp;&gt;&quot;&#x27;"><p data-gs-node="1"><span data-gs-text="0">line&#13;\nnul &lt;&amp;&gt;&quot;\'</span></p></main>';
const native=readFileSync(new URL('build/html-escape/native.html',root),'utf8');
assert.equal(native,expected,'native SSR mapping changed');
const nativeStdout=readFileSync(new URL('build/html-escape/native.stdout',root),'utf8');
const cases=[
  '',
  '�&#13;\n&lt;&amp;&gt;&quot;\'',
  '&lt;&amp;&gt;&quot;\''.repeat(96),
  'Goose '.repeat(128),
  'snowman ☃ / café',
];
const caseText=nativeStdout.split('\n--cases--\n')[1];
assert.equal(caseText,'\n'+cases.map(value=>value+'\n').join('')+'\n','native direct escaping corpus changed');
let wasmOutput=''; const memory={memory:null,memory64:false,reserve:null};
const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>{wasmOutput+=new TextDecoder().decode(b);},writeStderr:b=>{throw new Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(readFileSync(new URL('build/html-escape/conformance.wasm',root)),{goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected arg');},gs_os_write_file:()=>0n}});
memory.memory=instance.exports.memory; memory.reserve=instance.exports['goose.reserve']; instance.exports._start();
assert.equal(wasmOutput,nativeStdout,'Wasm generated model differs from native bytes');
const stream=readFileSync(new URL('build/html-escape/stream.html',root),'utf8');
assert.equal(stream,'line\r\nnul &lt;&amp;&gt;&quot;&#39;','stream renderer mapping changed');
const syntax=readFileSync(new URL('build/html-escape/syntax.html',root),'utf8');
assert.equal(syntax,'&lt;&amp;&gt;');
const report={format:1,status:'passed',source:{path:'tests/fixtures/html-escape/App.gsx',sha256:createHash('sha256').update(readFileSync(new URL('tests/fixtures/html-escape/App.gsx',root))).digest('hex')},native: native.length,stream: stream.length,wasm:'build/html-escape/conformance.wasm'};
const hashFile=name=>({path:name,sha256:createHash('sha256').update(readFileSync(new URL(name,root))).digest('hex')});
report.sourceInputs=['packages/compiler/common.goose','packages/compiler/emit.goose','packages/highlight/syntax.goose','packages/runtime/output/renderer.goose','tests/html_escape.py','tests/html_escape.mjs','tests/fixtures/html-escape/App.gsx','tests/fixtures/html-escape/stream.goose','tests/fixtures/html-escape/syntax.goose'].map(hashFile);
report.artifacts=['build/html-escape/html_escape_model.goose','build/html-escape/conformance','build/html-escape/conformance.wasm','build/html-escape/native.html','build/html-escape/native.stdout','build/html-escape/stream.html','build/html-escape/syntax.html'].map(hashFile);
writeFileSync(new URL('build/html-escape/checks.json',root),JSON.stringify(report,null,2)+'\n');
console.log('PASS HTML escaping exact native/stream/syntax mappings');
