import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const image = readFileSync(new URL('build/returning-record-projection/initial.bin', root));
const events = JSON.parse(readFileSync(new URL('build/returning-record-projection/events.json', root)));
const wasm = readFileSync(new URL('build/returning-record-projection/app.wasm', root));
function run(event) {
  const state={memory:null,memory64:false,reserve:null};
  const mem=createMemoryAccess(state); const writes=[];
  const imports={goose:createGooseImports(mem,{writeStdout(){},writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}}),env:{
    host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(image.length>destination.len)return 0n;destination.view.set(image);return BigInt(image.length);},
    host_text(id,...args){writes.push([Number(id),mem.readSliceUtf8(args).text]);},host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){},
  }};
  const api=new WebAssembly.Instance(new WebAssembly.Module(wasm),imports).exports; state.memory=api.memory; state.reserve=api['goose.reserve']; api._start(); assert.equal(api.resume(),1); assert.equal(writes.length,0); writes.length=0; api.event(event); api.flush(); return writes;
}
const promotedTrace=run(events.promote);
assert.deepEqual(promotedTrace.map(item=>item[0]), [0,1,2]);
const promoted=promotedTrace.map(item=>item[1]);
assert.deepEqual(promoted, ['adult','Bea π 🪿', '11']);
const lowered=run(events.lowerThreshold).map(item=>item[1]);
assert.deepEqual(lowered, ['adult']);
assert(promoted.some(value=>value==='Bea π 🪿') && promoted.some(value=>value==='11'));
console.log('PASS executed Wasm record-input projection updates and parent capture');
