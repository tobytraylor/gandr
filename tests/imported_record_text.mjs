import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const dir = new URL('build/imported-record-text/', root);
const initial = readFileSync(new URL('ready.bin', dir));
const updated = readFileSync(new URL('updated.bin', dir));
const memory = {memory:null, memory64:false, reserve:null};
const access = createMemoryAccess(memory);
let pointer = -1;
const textWrites = [];
const goose = createGooseImports(access, {writeStdout(){}, writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}});
const imports = {goose, env:{
  host_copy_state(destination,size){assert.equal(Number(size),initial.length);pointer=Number(destination);new Uint8Array(memory.memory.buffer,pointer,initial.length).set(initial);return 1;},
  host_text(id,...args){textWrites.push({id,text:access.readSliceUtf8(args).text});},
  host_schedule_flush(){}, host_remove(){},
}};
const api = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('client.wasm',dir))),imports).exports;
memory.memory=api.memory; memory.reserve=api['goose.reserve']; api._start(); assert.equal(api.resume(),1);
assert(pointer>=0,'host received the committed image destination');
const snapshot=()=>Buffer.from(new Uint8Array(memory.memory.buffer,pointer,initial.length));
assert.deepEqual(snapshot(),initial);
assert.notEqual(api.event(0),0n); assert.deepEqual(snapshot(),initial,'event stages without mutating committed image'); api.flush();
assert.deepEqual(snapshot(),updated,'client committed image matches native update'); assert.deepEqual(textWrites.map(write=>write.text),['Ada1','3']);
const writes=textWrites.length; assert.equal(api.event(1),0n,'unchanged source does not enqueue a duplicate update'); api.flush(); assert.equal(textWrites.length,writes);
api.dispose(); assert.equal(api.event(0),0n,'disposed client rejects later events');
console.log('PASS imported bounded text record client Wasm staged/committed update and disposal');
