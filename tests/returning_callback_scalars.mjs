import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const stateBytes = Buffer.from(readFileSync(new URL('build/returning-callback-scalars/initial.b64', root), 'utf8').trim(), 'base64');
const events = JSON.parse(readFileSync(new URL('build/returning-callback-scalars/events.json', root)));
const wasm = readFileSync(new URL('build/returning-callback-scalars/app.wasm', root));
function run(event) {
  const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); const trace=[];
  const imports={goose:createGooseImports(mem,{writeStdout(){},writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}}),env:{
    host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(stateBytes.length>destination.len)return 0n;destination.view.set(stateBytes);return BigInt(stateBytes.length);},
    host_text(id,...args){trace.push([Number(id),mem.readSliceUtf8(args).text]);},host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){},
  }};
  const api=new WebAssembly.Instance(new WebAssembly.Module(wasm),imports).exports;state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);assert.equal(trace.length,0,'resumption must not write initial DOM');trace.length=0;api.event(event);api.flush();return trace;
}
const toggle=run(events.toggle), rename=run(events.rename), zero=run(events.zero);
assert.deepEqual(toggle, [[events.bool,'true'],[events.mixed_string,'off'],[events.zero_bool,'false']], 'bool and bool-to-string projections update exactly');
assert.deepEqual(rename, [[events.string,'Ada 🪿'],[events.mixed_string,'Ada 🪿'],[events.echo,'Ada 🪿']], 'string input and zero-argument projections update exactly');
assert.deepEqual(zero, [[events.mixed_bool,'false'],[events.zero_int,'0']], 'numeric event updates i64-to-bool and zero-i64 projections exactly');
console.log('PASS generated Wasm observes bool, owned string and zero-argument returning projections');
