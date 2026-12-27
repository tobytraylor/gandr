import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root=process.cwd(), out=process.env.GANDR_LIFECYCLE_PROFILES_OUT||`${root}/build/lifecycle-profile-controls`;
function node(textContent=''){return {textContent,value:'',dataset:{},setAttribute(){},removeAttribute(){},remove(){},addEventListener(){},removeEventListener(){},querySelector(){return node();},contains(){return true;}};}
async function boot(dir,image,html,fetchImpl){
  const nodes=new Map(), source=readFileSync(`${out}/${html}`,'utf8');
  for(const m of source.matchAll(/data-gs-text=["'](\d+)["'][^>]*>([^<]*)/g))nodes.set(`[data-gs-text="${m[1]}"]`,node(m[2]));
  const view=node(); view.querySelector=s=>nodes.get(s)||node();
  const document={defaultView:{},querySelector:s=>s==='#solid-view'?view:(nodes.get(s)||node()),addEventListener(){},removeEventListener(){}};
  const app=await createSolid(new WebAssembly.Module(readFileSync(`${out}/${dir}.wasm`)),readFileSync(`${out}/${image}`),{document,fetch:fetchImpl,writeStdout(){}});
  return {app,nodes};
}
const d=JSON.parse(readFileSync(`${out}/default/generated/manifest.json`));
const df=Object.fromEntries(d.fields.map(f=>[f.name,Number(String(f.field).replace(/^v/,''))]));
const de=d.events.find(e=>e.instructions?.some(i=>String(i.code||'').includes('register_lifecycle'))).id;
const {app,nodes}=await boot('default','default-initial.bin','default-initial.html',async()=>{throw new Error('default refetched');});
assert(app.accepted); await new Promise(r=>setTimeout(r,0)); assert.equal(app.exports.read(df.setup),1n);
assert.notEqual(app.exports.event(de),0n); app.exports.flush();
assert.equal(app.exports.read(df.local),2n); assert.equal(app.exports.read(df.settled),1n);
const labelBinding=d.bindings.find(b=>b.code===`s.v${df.label}`); assert(labelBinding);
assert.equal(nodes.get(`[data-gs-text="${labelBinding.id}"]`).textContent,'after'); app.dispose();

const a=JSON.parse(readFileSync(`${out}/actions/generated/manifest.json`));
const af=Object.fromEntries(a.fields.map(f=>[f.name,Number(String(f.field).replace(/^v/,''))]));
const ae=a.actions[0].event, pending=[];
const {app:act}=await boot('actions','actions-initial.bin','actions-initial.html',(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject})));
assert(act.accepted); await new Promise(r=>setTimeout(r,0)); assert.equal(act.exports.read(af.setup),1n);
assert.notEqual(act.exports.event(ae),0n); act.exports.flush(); assert.equal(pending.length,1); assert.equal(act.exports.read(af.local),2n); assert.equal(act.exports.read(af.settled),0n);
assert.equal(act.exports.event(ae),0n); assert.equal(pending.length,1); assert.equal(act.exports.read(af.settled),0n);
const response=readFileSync(`${out}/actions-rpc-success.txt`); pending[0].resolve(new Response(response,{status:200}));
for(let i=0;i<100&&act.exports.status()!==2;i++)await new Promise(r=>setTimeout(r,1)); act.exports.flush(); await new Promise(r=>setTimeout(r,0)); act.exports.flush();
assert.equal(act.exports.read(af.settled),1n); act.dispose();
console.log('PASS default/actions lifecycle O2 client traces');
