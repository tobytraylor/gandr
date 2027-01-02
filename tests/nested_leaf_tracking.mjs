import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const stateBytes = Buffer.from(readFileSync(new URL('build/nested-leaf-tracking/initial.b64', root), 'utf8').trim(), 'base64');
const events = JSON.parse(readFileSync(new URL('build/nested-leaf-tracking/events.json', root)));
const wasm = readFileSync(new URL('build/nested-leaf-tracking/app.wasm', root));
function run(event) {
  const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); const trace=[];
  const imports={goose:createGooseImports(mem,{writeStdout(){},writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}}),env:{
    host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(stateBytes.length>destination.len)return 0n;destination.view.set(stateBytes);return BigInt(stateBytes.length);},
    host_text(id,...args){trace.push([Number(id),mem.readSliceUtf8(args).text]);},host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){},
  }};
  const api=new WebAssembly.Instance(new WebAssembly.Module(wasm),imports).exports;state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);assert.equal(trace.length,0);trace.length=0;api.event(event);api.flush();return trace;
}
assert.deepEqual(run(events.home_city), [[0,'Golden']], 'nested home.city publishes alone');
assert.deepEqual(run(events.home_zip), [[1,'80401'], [4,'401']], 'nested home.zip and its memo publish together');
assert.deepEqual(run(events.office_city), [[2,'Golden']], 'repeated Address paths remain distinct');
assert.deepEqual(run(events.active), [[3,'false']], 'nested record leaf publication includes direct bool leaves');
console.log('PASS generated Wasm nested record leaves publish exact sibling paths');
