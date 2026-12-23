import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const stateBytes = Buffer.from(readFileSync(new URL('build/returning-context-callbacks/initial.b64', root), 'utf8').trim(), 'base64');
const event = JSON.parse(readFileSync(new URL('build/returning-context-callbacks/event.json', root))).id;
const wasm = readFileSync(new URL('build/returning-context-callbacks/app.wasm', root));
const state = {memory:null, memory64:false, reserve:null};
const trace = [];
const mem = createMemoryAccess(state);
const imports = {goose:createGooseImports(mem, {writeStdout(){}, writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}}), env:{
  host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(stateBytes.length>destination.len)return 0n;destination.view.set(stateBytes);return BigInt(stateBytes.length);},
  host_text(id,...args){trace.push([Number(id), mem.readSliceUtf8(args).text]);}, host_attribute(){}, host_class(){}, host_property(){}, host_remove(){}, host_schedule_flush(){},
}};
const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
state.memory = api.memory; state.reserve = api['goose.reserve']; api._start();
assert.equal(api.resume(), 1);
assert.equal(trace.length, 0, 'resume must not rewrite initial text');
trace.length = 0; api.event(event); api.flush();
assert.deepEqual(trace, [[0, '14']], 'only the inherited projection binding updates');
api.dispose(); const writesAfterDispose = trace.length;
assert.equal(api.event(event), 0n); assert.equal(api.flush(), 0n);
assert.equal(trace.length, writesAfterDispose, 'disposed app ignores the late event');
console.log('PASS inherited returning callback Wasm resume and captured update');
