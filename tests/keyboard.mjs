// Execute real Wasm text events and compare each committed image with native.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const out='build/keyboard-check',initial=readFileSync(out+'/initial.bin');
const state={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(state);
let payload=new Uint8Array(),writes=[],captured=null;
const imports={goose:createGooseImports(mem,{writeStderr:bytes=>{throw Error(new TextDecoder().decode(bytes));}}),env:{
  host_copy_frame_v1(...args){const destination=mem.readSliceView(args);assert.ok(destination.len>=initial.length);destination.view.set(initial);return BigInt(initial.length);},
  host_test_state_frame(...args){captured=Buffer.from(mem.readSlice(args).bytes);},
  host_input_text(...args){const target=mem.readSliceView(args);target.view.set(payload);return BigInt(payload.length);},
  host_text(id,...args){writes.push(mem.readSliceUtf8(args).text);},
  host_attribute(){},host_property(){},host_class(){},host_remove(){},host_schedule_flush(){}
}};
const api=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(out+'/app.wasm')),imports).exports;
state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);api.test_capture_state();assert.deepEqual(writes,[]);
const image=()=>captured;
for(const [key,label] of [['Enter','enter'],['é','unicode'],[null,'reset']]) {
  const before=image();
  if(key===null)api.event(1);else{payload=new TextEncoder().encode(key);api.event_text(0,0n);}
  assert.deepEqual(image(),before,'events stage before publication');api.flush();api.test_capture_state();
  assert.deepEqual(image(),readFileSync(out+'/'+label+'.bin'),label+' native/Wasm state bytes');
}
assert.deepEqual(writes,['Enter','é','']);
writeFileSync(out+'/execution-checks.json',JSON.stringify({nativeWasmStateParity:['Enter','é','reset'],stagedBeforeFlush:true,completedResumeWrites:0})+'\n');
console.log('keyboard native/Wasm key execution parity passed');
