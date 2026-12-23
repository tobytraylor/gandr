import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root=new URL('../build/nested-record-effect/',import.meta.url);
const output=[];
const observations=[]; let pending='';
const nodes=new Map();
const nodeFor=selector=>{if(!nodes.has(selector))nodes.set(selector,{textContent:'',setAttribute(){},removeAttribute(){},remove(){}});return nodes.get(selector);};
// Resumption starts with the server-rendered DOM, including bindings whose
// leaves do not change on the next event. Read the actual native HTML rather
// than relying on a whole-record publication to populate the test DOM.
const initialHtml=readFileSync(new URL('initial.html',root),'utf8');
const initialBindings=[...initialHtml.matchAll(/<span data-gs-text="(\d+)"[^>]*>([^<]*)<\/span>/g)];
assert.equal(initialBindings.length,3);
for(const [,id,text] of initialBindings)nodeFor(`[data-gs-text="${id}"]`).textContent=text;
const view={querySelector:nodeFor,remove(){}};
const document={querySelector:selector=>selector==='#solid-view'?view:nodeFor(selector)};
const app=await createSolid(new WebAssembly.Module(readFileSync(new URL('client.wasm',root))),readFileSync(new URL('state.bin',root)),{document,writeStdout:b=>{const chunk=new TextDecoder().decode(b);output.push(chunk);pending+=chunk;while(pending.includes('\n')){const end=pending.indexOf('\n');const line=pending.slice(0,end+1);pending=pending.slice(end+1);observations.push({line,city:nodes.get('[data-gs-text="0"]')?.textContent??null,active:nodes.get('[data-gs-text="1"]')?.textContent??null,visits:nodes.get('[data-gs-text="2"]')?.textContent??null});}}});
assert(app.accepted);
const text=()=>output.join('');
assert.equal(text(),'whole=Denver active=false visits=0\nvisits=0\n');
assert.deepEqual(observations.map(item=>item.line),['whole=Denver active=false visits=0\n','visits=0\n']);
let count=text();
app.exports.event(0); app.exports.flush();
assert.equal(text().slice(count.length),'whole=Boulder active=false visits=0\n');
assert.deepEqual(observations.at(-1),{line:'whole=Boulder active=false visits=0\n',city:'Boulder',active:'false',visits:'0'});
assert.equal(nodes.get('[data-gs-text="0"]').textContent,'Boulder');
assert.equal(nodes.get('[data-gs-text="1"]').textContent,'false');
assert.equal(nodes.get('[data-gs-text="2"]').textContent,'0');
count=text();
app.exports.event(1); app.exports.flush();
assert.equal(text(),count);
count=text();
app.exports.event(2); app.exports.flush();
assert.equal(text().slice(count.length),'whole=Boulder active=false visits=1\nvisits=1\n');
assert.deepEqual(observations.slice(-2),[
  {line:'whole=Boulder active=false visits=1\n',city:'Boulder',active:'false',visits:'1'},
  {line:'visits=1\n',city:'Boulder',active:'false',visits:'1'},
]);
assert.equal(nodes.get('[data-gs-text="1"]').textContent,'false');
assert.equal(nodes.get('[data-gs-text="2"]').textContent,'1');
count=text();
app.exports.event(3); app.exports.flush();
assert.equal(text().slice(count.length),'whole=Boulder active=true visits=1\n');
assert.deepEqual(observations.at(-1),{line:'whole=Boulder active=true visits=1\n',city:'Boulder',active:'true',visits:'1'});
assert.equal(nodes.get('[data-gs-text="1"]').textContent,'true');
assert.equal(nodes.get('[data-gs-text="2"]').textContent,'1');
app.dispose();
assert.equal(app.exports.event(0),0n);
console.log('PASS nested-record effects compare nested text, bool and integer leaves with disposal');
