import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root=fileURLToPath(new URL('../',import.meta.url));
const out=process.env.GANDR_LIFECYCLE_OUT||root+'build/lifecycle-flush-callbacks';
const plan=JSON.parse(readFileSync(`${out}/plan.json`));
const f=plan.fields, pending=[], nodes=new Map(), effects=[]; let stdout='';
function node(textContent=''){return {textContent,value:'',dataset:{},setAttribute(){},removeAttribute(){},remove(){},addEventListener(){},removeEventListener(){},querySelector(s){return nodes.get(s)||node();},contains(){return true;}};}
for(const m of readFileSync(`${out}/initial.html`,'utf8').matchAll(/data-gs-text=["'](\d+)["'][^>]*>([^<]*)/g))nodes.set(`[data-gs-text="${m[1]}"]`,node(m[2]));
const localNode=nodes.get(`[data-gs-text="${plan.localText}"]`);
const view=node(); view.querySelector=s=>nodes.get(s)||node();
const dom={defaultView:{},querySelector(s){if(s==='#solid-view')return view;return nodes.get(s)||node();},addEventListener(){},removeEventListener(){}};
const app=await createSolid(new WebAssembly.Module(readFileSync(`${out}/app.wasm`)),readFileSync(`${out}/initial.bin`),{document:dom,fetch:(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject})),writeStdout:b=>{stdout+=new TextDecoder().decode(b);if(stdout.endsWith('\n')){effects.push({line:stdout.trim(),local:localNode?.textContent});stdout='';}}});
assert(app.accepted); assert.equal(pending.length,0); assert.equal(app.exports.read(f.setup),1n);
const read=()=>({input:app.exports.read(f.input),value:app.exports.read(f.value),local:app.exports.read(f.local),order:app.exports.read(f.order),settled:app.exports.read(f.settled),seen:app.exports.read(f.seen),setup:app.exports.read(f.setup)});
assert.deepEqual(read(),{input:1n,value:1n,local:0n,order:0n,settled:0n,seen:-1n,setup:1n});
assert.notEqual(app.exports.event(plan.event),0n); app.exports.flush(); assert.equal(pending.length,1); assert.deepEqual(read(),{input:1n,value:1n,local:2n,order:12n,settled:0n,seen:-1n,setup:1n});
const response=new Response('2',{status:200}); pending.shift().resolve(response); for(let i=0;i<100&&app.exports.read(f.value)!==2n;i++)await new Promise(r=>setTimeout(r,1)); app.exports.flush(); assert.equal(app.exports.read(f.value),2n); assert.equal(app.exports.read(f.settled),1n); assert.equal(app.exports.read(f.seen),0n);
assert(effects.some(e=>e.line.includes('lifecycle-local=1')&&e.local==='1')); assert(effects.some(e=>e.line.includes('lifecycle-local=2')&&e.local==='2'));
app.dispose(); assert.equal(app.exports.event(plan.event),0n); assert.equal(app.exports.flush(),0n);
writeFileSync(`${out}/wasm-checks.json`,JSON.stringify({checks:['SSR inert/resume setup','ordered onFlush while pending','onSettled after response','dispose suppresses late lifecycle work'],effects},null,2)+'\n');
console.log('PASS lifecycle callbacks generated O2 Wasm trace');
