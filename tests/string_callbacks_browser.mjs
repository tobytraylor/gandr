import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root='build/string-callbacks/app';
const textNodes=new Map([[2,{textContent:'one'}],[3,{textContent:'two'}]]);
const nodes=new Map();for(const id of [0,1,2,3,4,5,6])nodes.set(id,{textContent:'',setAttribute(){},removeAttribute(){},getAttribute(){return null;}});
const document={defaultView:{},querySelector(selector){let m=selector.match(/^\[data-gs-text="(\d+)"\]$/);if(m)return textNodes.get(Number(m[1]))||null;m=selector.match(/^\[data-gs-node="(\d+)"\]$/);return m?nodes.get(Number(m[1])):null;}};
const app=await createSolid(new WebAssembly.Module(readFileSync(`${root}/app.wasm`)),readFileSync(`${root}/state.bin`),{document,writeStdout:()=>{}});assert.equal(app.accepted,true);
app.exports.event(2);await Promise.resolve();await Promise.resolve();
app.exports.event(1);await Promise.resolve();await Promise.resolve();assert.equal(textNodes.get(3).textContent,'updated');assert.equal(textNodes.get(2).textContent,'one');
app.exports.event(0);await Promise.resolve();await Promise.resolve();assert.equal(textNodes.get(2).textContent,'hello');
const writes=app.metrics.textWrites.length;app.exports.event(99);await Promise.resolve();await Promise.resolve();assert.equal(app.metrics.textWrites.length,writes);app.dispose();
console.log('string callback browser checks passed');
