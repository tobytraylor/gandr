import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root='build/hidden-attribute-checks/app';
const nodes=new Map();
for(const id of [0,1,2,3,4]) nodes.set(id,{attrs:new Map(),setAttribute(name,value){this.attrs.set(name,String(value));},removeAttribute(name){this.attrs.delete(name);},getAttribute(name){return this.attrs.get(name)??null;}});
const document={defaultView:{},querySelector(selector){const m=selector.match(/^\[data-gs-node="(\d+)"\]$/);return m?nodes.get(Number(m[1])):null;}};
const app=await createSolid(new WebAssembly.Module(readFileSync(`${root}/app.wasm`)),readFileSync(`${root}/state.bin`),{document,writeStdout:()=>{}});
assert.equal(app.accepted,true);
assert.equal(nodes.get(2).getAttribute('hidden'),null);
app.exports.event(0);await Promise.resolve();await Promise.resolve();
assert.equal(nodes.get(2).getAttribute('hidden'),'');
app.exports.event(0);await Promise.resolve();await Promise.resolve();
assert.equal(nodes.get(2).getAttribute('hidden'),null);
assert(app.metrics.attributeWrites.some(w=>w.name==='hidden'&&w.value==='true'));
assert(app.metrics.attributeWrites.some(w=>w.name==='hidden'&&w.value==='false'));
app.dispose();
console.log('hidden attribute browser bridge checks passed');
