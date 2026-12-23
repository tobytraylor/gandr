import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';
const dir=new URL('../build/nested-async-view/',import.meta.url),held=[];
const nodes=new Map([['0',{textContent:'view 🪿'}],['1',{textContent:'7'}],['2',{textContent:'true'}]]);
const root={querySelector(selector){const match=/data-gs-text="(\d+)"/.exec(selector);return match?nodes.get(match[1]):null;},remove(){}};
const app=await createSolid(new WebAssembly.Module(readFileSync(new URL('client.wasm',dir))),readFileSync(new URL('state.bin',dir)),{
  document:{querySelector:selector=>selector==='#solid-view'?root:null},
  fetch:(url,options)=>new Promise(resolve=>held.push({url,options,resolve})),
});
assert(app.accepted);
assert.equal(app.tasks.trace.length,0);
assert.equal(app.metrics.textWrites.length,0);
app.exports.event(0);
app.exports.flush();
for(let i=0;held.length<1&&i<100;i++)await new Promise(r=>setTimeout(r,5));
assert.equal(held.length,1);
held[0].resolve(new Response('-1'));
for(let i=0;app.exports.status()===1&&i<100;i++)await new Promise(r=>setTimeout(r,5));
assert.equal(app.exports.status(),2);
assert.equal(nodes.get('1').textContent,'-1');
assert.equal(nodes.get('2').textContent,'false');
assert.equal(app.metrics.textWrites.length,2);
app.dispose();
console.log('nested async-view: native image resumed and nested UTF-8 refresh completed');
