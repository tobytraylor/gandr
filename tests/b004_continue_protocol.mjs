// Generated action delivery proof; native continuation scheduling is checked
// separately by the RPC/owner probes in b004_continue_protocol.py.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const out=process.env.GANDR_CONTINUE_OUT;
assert(out,'GANDR_CONTINUE_OUT is required');
const plan=JSON.parse(readFileSync(`${out}/plan.json`));
const manifest=JSON.parse(readFileSync(`${out}/manifest.json`));
const action=manifest.actions[0];
assert(action && manifest.actions.length===1);
const field=id=>Number(String(id).replace(/^v/,''));
const input=field(plan.inputField),result=field(plan.resultField),pendingField=field(action.pending);
assert.equal(plan.eventId,action.event);
const expected=BigInt(plan.expectedResult),inputValue=BigInt(plan.inputValue);
const html=readFileSync(`${out}/initial.html`,'utf8');
const bindings=manifest.bindings.filter(b=>b.kind==='text');
assert.equal(bindings.length,2);
const nodes=new Map(),pending=[];
function node(value='') {
  return {textContent:value,value:'',dataset:{},disabled:false,checked:false,
    setAttribute(){},removeAttribute(){},remove(){},addEventListener(){},removeEventListener(){},contains(){return true;},querySelector(){return node();}};
}
for(const m of html.matchAll(/data-gs-text=["'](\d+)["'][^>]*>([^<]*)/g))nodes.set(`[data-gs-text="${m[1]}"]`,node(m[2]));
for(const b of bindings)assert(nodes.has(`[data-gs-text="${b.id}"]`),'each binding must be seeded by native SSR');
const root=node();root.querySelector=selector=>nodes.get(selector)||node();
const dom={defaultView:{},activeElement:null,querySelector:selector=>selector==='#solid-view'?root:nodes.get(selector)||node(),addEventListener(){},removeEventListener(){}};
const app=await createSolid(new WebAssembly.Module(readFileSync(`${out}/client.wasm`)),readFileSync(`${out}/initial.bin`),{
  document:dom,fetch:(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject})),
  writeStderr(text){throw Error(text);},
});
const pause=()=>new Promise(resolve=>setTimeout(resolve,1));
async function until(check,label){for(let i=0;i<200&&!check();i++)await pause();assert(check(),label);}
const texts=()=>bindings.map(b=>nodes.get(`[data-gs-text="${b.id}"]`).textContent);
const metrics=()=>JSON.stringify(Object.fromEntries(Object.entries(app.metrics).filter(([,v])=>Array.isArray(v))));
const bodyText=body=>typeof body==='string'?body:new TextDecoder().decode(body);
assert(app.accepted);assert.equal(pending.length,0,'SSR must not refetch');
assert.equal(app.metrics.textWrites.length,0,'SSR must retain native DOM');
assert.equal(app.exports.read(input),inputValue);assert.equal(app.exports.read(result),0n);assert.equal(app.exports.read(pendingField),0n);
const initialTexts=texts();assert.deepEqual(initialTexts,[String(plan.inputValue),'0']);
assert.notEqual(app.exports.event(plan.eventId),0n);app.exports.flush();
await until(()=>pending.length===1,'one typed public action RPC');
const held=pending.shift();
assert.equal(held.url,plan.endpoint);assert.equal(bodyText(held.options.body),String(plan.inputValue));
assert(held.options.signal&&!held.options.signal.aborted);
assert.deepEqual(texts(),initialTexts);assert.equal(app.exports.read(result),0n);assert.equal(app.exports.read(pendingField),1n);
const beforeBusy={texts:texts(),metrics:metrics()};
assert.equal(app.exports.event(plan.eventId),0n);app.exports.flush();
assert.equal(pending.length,0,'busy action must not duplicate RPC');assert.deepEqual(texts(),beforeBusy.texts);assert.equal(metrics(),beforeBusy.metrics);
const response=readFileSync(plan.responsePath??`${out}/response.txt`);
held.resolve(new Response(response,{status:200}));
await until(()=>app.exports.read(result)===expected&&app.exports.read(pendingField)===0n,'native encoded result publishes');
assert.deepEqual(texts(),[String(plan.inputValue),String(plan.expectedResult)]);
assert.notEqual(app.exports.event(plan.eventId),0n);app.exports.flush();
await until(()=>pending.length===1,'second request starts after retirement');
const late=pending.shift();assert.equal(bodyText(late.options.body),String(plan.inputValue));
app.dispose();assert(late.options.signal.aborted,'disposal must abort held RPC');
const disposed={texts:texts(),metrics:metrics()};
late.resolve(new Response(response,{status:200}));
for(let i=0;i<10;i++)await pause();
assert.equal(app.exports.event(plan.eventId),0n);app.exports.flush();
assert.deepEqual(texts(),disposed.texts);assert.equal(metrics(),disposed.metrics);
console.log('PASS B004 generated action RPC SSR, pending/busy retention, native result, disposal and late suppression');
