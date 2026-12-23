import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const stateBytes = Buffer.from(readFileSync(new URL('build/returning-callbacks/initial.b64', root), 'utf8').trim(), 'base64');
const events = JSON.parse(readFileSync(new URL('build/returning-callbacks/events.json', root)));
const wasm = readFileSync(new URL('build/returning-callbacks/app.wasm', root));
function run(event) {
  const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); const trace=[];
  const imports={goose:createGooseImports(mem,{writeStdout(){},writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}}),env:{
    host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(stateBytes.length>destination.len)return 0n;destination.view.set(stateBytes);return BigInt(stateBytes.length);},
    host_text(id,...args){trace.push([Number(id),mem.readSliceUtf8(args).text]);},host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){},
  }};
  const api=new WebAssembly.Instance(new WebAssembly.Module(wasm),imports).exports;state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);trace.length=0;api.event(event);api.flush();return trace;
}
const amount=run(events.amount), offset=run(events.offset);
assert(amount.some(([,text])=>text==='14'), 'amount update recomputes projected child text');
assert(offset.some(([,text])=>text==='14'), 'captured owner dependency update recomputes projected child text');
console.log('PASS returning callback updates from explicit argument and captured owner dependency');
