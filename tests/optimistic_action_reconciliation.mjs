import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const out=process.env.GANDR_OPTIMISTIC_OUT;
const fields=Object.fromEntries(Object.entries(JSON.parse(process.env.GANDR_OPTIMISTIC_FIELDS)).map(([name,id])=>[name,Number(String(id).replace(/^v/,''))]));
const events=JSON.parse(process.env.GANDR_OPTIMISTIC_EVENTS);
const manifest=JSON.parse(readFileSync(`${out}/manifest.json`));
const wasm=new WebAssembly.Module(readFileSync(`${out}/app.wasm`));
const image=readFileSync(`${out}/initial.bin`), pending=[], nodes=new Map();
function node(textContent=''){return {textContent,value:'',dataset:{},disabled:false,checked:false,setAttribute(){},removeAttribute(){},remove(){},addEventListener(){},removeEventListener(){},querySelector(s){return nodes.get(s)||node();},contains(){return true;}};}
const initialHtml=readFileSync(`${out}/initial.html`,'utf8');
for(const match of initialHtml.matchAll(/data-gs-text=["'](\d+)["'][^>]*>([^<]*)/g))nodes.set(`[data-gs-text="${match[1]}"]`,node(match[2]));
const view=node();
const dom={defaultView:{},activeElement:null,querySelector(s){if(s==='#solid-view')return view;let n=nodes.get(s);if(!n){n=node();nodes.set(s,n);}return n;},addEventListener(){},removeEventListener(){}};
view.querySelector=s=>nodes.get(s)||node();
const bodyText=body=>typeof body==='string'?body:new TextDecoder().decode(body instanceof Uint8Array?body:(body?.buffer?new Uint8Array(body.buffer,body.byteOffset||0,body.byteLength):body));
const app=await createSolid(wasm,image,{document:dom,fetch:(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject})),writeStdout(){}});
assert(app.accepted); assert.equal(pending.length,0,'SSR frame must not refetch');
assert.equal(app.metrics.textWrites.length,0,'SSR frame must not write DOM on resume');
const bindingIds=manifest.bindings.filter(b=>b.kind==='text').map(b=>b.id);
assert.equal(bindingIds.length,3);
for(const id of bindingIds) assert(nodes.has(`[data-gs-text="${id}"]`),'SSR must seed each binding');
const pendingField=Number(String(manifest.actions[0].pending).replace(/^v/,''));
const read=()=>({draft:app.exports.read(fields.draft),proposal:app.exports.read(fields.proposal),confirmed:app.exports.read(fields.confirmed),attempted:app.exports.read(fields.attempted),pending:app.exports.read(pendingField)});
const readLatest=()=>({proposal:app.exports.read_latest(fields.proposal),attempted:app.exports.read_latest(fields.attempted),pending:app.exports.read_latest(pendingField)});
const domValues=()=>manifest.bindings.filter(b=>b.kind==='text').map(b=>nodes.get(`[data-gs-text="${b.id}"]`)?.textContent??'');
assert.deepEqual(read(),{draft:1n,proposal:0n,confirmed:0n,attempted:0n,pending:0n}); assert.deepEqual(domValues(),['1','0','false']);

assert.notEqual(app.exports.event(events.submit),0n);
assert.deepEqual(read(),{draft:1n,proposal:0n,confirmed:0n,attempted:0n,pending:0n});
assert.deepEqual(readLatest(),{proposal:1n,attempted:1n,pending:1n},'prefix remains queued before flush');
app.exports.flush();
assert.deepEqual(read(),{draft:1n,proposal:1n,confirmed:0n,attempted:1n,pending:1n}); assert.deepEqual(domValues(),['1','1','true']);
assert.equal(pending.length,1,'one typed RPC request captured');
assert.equal(bodyText(pending[0].options.body),'1','arguments use committed entry state');
assert.notEqual(app.exports.event(events.edit),0n); app.exports.flush();
assert.deepEqual(read(),{draft:2n,proposal:1n,confirmed:0n,attempted:1n,pending:1n});
const beforeDuplicate={state:read(),dom:domValues(),writes:app.metrics.textWrites.length,properties:app.metrics.propertyWrites.length,pending:pending.length};
assert.equal(app.exports.event(events.submit),0n,'busy duplicate suppressed'); app.exports.flush();
assert.deepEqual(read(),beforeDuplicate.state); assert.deepEqual(domValues(),beforeDuplicate.dom); assert.equal(app.metrics.textWrites.length,beforeDuplicate.writes); assert.equal(app.metrics.propertyWrites.length,beforeDuplicate.properties); assert.equal(pending.length,1);

pending.shift().resolve(new Response('',{status:503}));
for(let i=0;i<100&&app.exports.read(pendingField)!==0n;i++)await new Promise(r=>setTimeout(r,1));
assert.deepEqual(read(),{draft:2n,proposal:1n,confirmed:0n,attempted:1n,pending:0n}); assert.deepEqual(domValues(),['2','0','true']);

assert.notEqual(app.exports.event(events.submit),0n); app.exports.flush(); assert.equal(pending.length,1,'retry request captured');
assert.equal(bodyText(pending[0].options.body),'2','retry uses newest committed draft');
pending.shift().resolve(new Response(readFileSync(`${out}/rpc-success.txt`,'utf8').trim(),{status:200}));
for(let i=0;i<100&&app.exports.read(pendingField)!==0n;i++)await new Promise(r=>setTimeout(r,1));
assert.deepEqual(read(),{draft:2n,proposal:2n,confirmed:20n,attempted:1n,pending:0n}); assert.deepEqual(domValues(),['2','20','true']);

assert.notEqual(app.exports.event(events.submit),0n); app.exports.flush();
const disposedRequest=pending[0]; assert(disposedRequest); app.dispose();
assert.equal(disposedRequest.options.signal.aborted,true,'dispose aborts pending RPC');
const callbackCounts=()=>Object.fromEntries(Object.entries(app.metrics).filter(([,v])=>Array.isArray(v)).map(([k,v])=>[k,v.length]));
const afterDispose={dom:domValues(),callbacks:callbackCounts()};
for(const request of pending.splice(0))request.resolve(new Response('999',{status:200}));
await new Promise(r=>setTimeout(r,10)); assert.equal(app.tasks.pending(),0,'disposed action drains');
assert.equal(app.exports.event(events.submit),0n); assert.equal(app.exports.flush(),0n);
assert.deepEqual(domValues(),afterDispose.dom); assert.deepEqual(callbackCounts(),afterDispose.callbacks,'late work has no host callbacks');
console.log('PASS generated Wasm action RPC failure/retry/busy/draft/disposal trace');
