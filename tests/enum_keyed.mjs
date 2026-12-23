import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = path.dirname(fileURLToPath(import.meta.url));
const dir = path.join(root, '../build/enum-keyed');
const image = readFileSync(path.join(dir, 'initial.bin'));
const state = {memory:null, memory64:false, reserve:null}; const mem=createMemoryAccess(state); let pointer=0; const text=[]; const rows=[];
const imports={goose:createGooseImports(mem,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{
  host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(image.length>destination.len)return 0n;destination.view.set(image);return BigInt(image.length);},
  host_text(id,...args){text.push({id:Number(id),value:mem.readSliceUtf8(args).text});},host_attribute(){},host_class(){},host_property(){},
  host_row_place(...args){rows.push(['place',...args.slice(0,4).map(Number)]);},host_row_remove(...args){rows.push(['remove',...args.map(Number)]);},host_schedule_flush(){},host_remove(){}
}};
const api=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(dir,'app.wasm'))),imports).exports; state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);
assert.deepEqual([0,1].map(i=>Number(api.group_key(0,BigInt(i)))),[1,2]);
api.event(0);api.flush();assert(text.some(item=>item.value==='Locale.es'));
assert.notEqual(api.event_scoped(2,1n),0n);api.flush();assert.equal(api.read(2),1n);
api.event(1);api.flush();assert.deepEqual([0,1].map(i=>Number(api.group_key(0,BigInt(i)))),[2,1]);
assert.equal(api.read(2),1n);
console.log('PASS Wasm keyed enum update, row-local event and reorder retain the collection key model');
