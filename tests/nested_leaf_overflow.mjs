import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url); const bytes=Buffer.from(readFileSync(new URL('build/nested-leaf-overflow/initial.b64',root),'utf8').trim(),'base64'); const events=JSON.parse(readFileSync(new URL('build/nested-leaf-overflow/events.json',root))); const wasm=readFileSync(new URL('build/nested-leaf-overflow/app.wasm',root));
function run(event){const s={memory:null,memory64:false,reserve:null};const mem=createMemoryAccess(s);const trace=[];const imports={goose:createGooseImports(mem,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(bytes.length>destination.len)return 0n;destination.view.set(bytes);return BigInt(bytes.length);},host_text(id,...a){trace.push([Number(id),mem.readSliceUtf8(a).text]);},host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){}}};const api=new WebAssembly.Instance(new WebAssembly.Module(wasm),imports).exports;s.memory=api.memory;s.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);assert.equal(trace.length,0);trace.length=0;api.event(event);api.flush();return trace;}
assert.deepEqual(run(events.bit63), [[63,'1'], [64,'0']], 'bit63 stays a valid u64 token while the overflow binding remains conservative');
assert.deepEqual(run(events.overflow), [[64,'1']], 'bit64 overflow falls back to a conservative binding check');
console.log('PASS nested leaf token boundary host traces');
