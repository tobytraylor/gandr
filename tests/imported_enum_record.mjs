import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = path.dirname(fileURLToPath(import.meta.url));
const out = path.resolve(process.argv[2]);
const image = readFileSync(path.join(out, 'state.bin'));
const state = {memory:null, memory64:false, reserve:null};
const memory = createMemoryAccess(state); const text = new Map();
const imports = {goose:createGooseImports(memory,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{
  host_copy_frame_v1(...args){const d=memory.readSliceView(args);if(image.length>d.len)return 0n;d.view.set(image);return BigInt(image.length);},
  host_text(id,...args){text.set(Number(id),memory.readSliceUtf8(args).text);}, host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){},
}};
const api = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(out,'client.wasm'))),imports).exports;
state.memory=api.memory; state.reserve=api['goose.reserve']; api._start();
assert.equal(api.resume(),1); assert.equal(text.size,0);
assert.notEqual(api.event(0),0n); assert.notEqual(api.flush(),0n);
assert.deepEqual([...text.entries()], [[0,'0'],[1,'Mode.cold'],[2,'π -1']]);
const corrupted=readFileSync(path.join(out, 'bad-state.bin'));
const badState={memory:null,memory64:false,reserve:null}; const badMemory=createMemoryAccess(badState); let badWrites=0;
const badImports={goose:createGooseImports(badMemory,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{
  host_copy_frame_v1(...args){const d=badMemory.readSliceView(args);if(corrupted.length>d.len)return 0n;d.view.set(corrupted);return BigInt(corrupted.length);},
  host_text(){badWrites++;},host_attribute(){badWrites++;},host_class(){badWrites++;},host_property(){badWrites++;},host_remove(){badWrites++;},host_schedule_flush(){badWrites++;},
}};
const badApi=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(out,'client.wasm'))),badImports).exports;
badState.memory=badApi.memory; badState.reserve=badApi['goose.reserve']; badApi._start(); assert.equal(badApi.resume(),0); assert.equal(badWrites,0);
console.log('PASS actual Wasm imported enum-record event and malformed-frame rejection');
