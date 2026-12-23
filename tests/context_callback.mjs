import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url); const wasm = readFileSync(new URL('build/b011-context-callback/app.wasm', root));
const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state);
const imports={goose:createGooseImports(mem,{writeStdout(){},writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}}),env:{host_text(){},host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){},host_copy_frame_v1(){return 0n;}}};
const api=new WebAssembly.Instance(new WebAssembly.Module(wasm),imports).exports; state.memory=api.memory; state.reserve=api['goose.reserve']; api._start(); api.test_seed(); assert.equal(api.read(0),0n); assert.notEqual(api.event(0),0n); assert.notEqual(api.flush(),0n); assert.equal(api.read(0),5n);
console.log('PASS Wasm inherited callback dispatches into owner state');
