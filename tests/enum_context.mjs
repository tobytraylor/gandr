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
const memory = createMemoryAccess(state); let pointer=0; const text=[];
const imports = {goose:createGooseImports(memory,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{
  host_copy_frame_v1(...args){const destination=memory.readSliceView(args);if(image.length>destination.len)return 0n;destination.view.set(image);return BigInt(image.length);},
  host_text(_id,...args){text.push(memory.readSliceUtf8(args).text);},host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){}
}};
const api = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(out,'client.wasm'))),imports).exports;
state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);assert.equal(text.length,0);
assert.notEqual(api.event(0),0n);assert.notEqual(api.flush(),0n);assert.equal(text.at(-1),'Locale.es');
console.log('PASS actual Wasm imported-enum ancestor context update');
