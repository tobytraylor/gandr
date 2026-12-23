import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const dir='build/route-layouts-review/model/',state={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(state),initial=readFileSync(dir+'state0.bin'),writes=[];let captured=null;
const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(dir+'client.wasm')),{goose:createGooseImports(mem,{writeStdout(){},writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{host_copy_frame_v1(...args){const destination=mem.readSliceView(args);assert.ok(destination.len>=initial.length);destination.view.set(initial);return BigInt(initial.length);},host_test_state_frame(...args){captured=Buffer.from(mem.readSlice(args).bytes);},host_text(id,...args){writes.push({id:Number(id),value:mem.readSliceUtf8(args).text});},host_attribute(){},host_property(){},host_schedule_flush(){},host_remove(){}}});
const api=instance.exports;state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);api.test_capture_state();assert.deepEqual(writes,[]);
const events=[2,0,1,2];for(let i=0;i<events.length;i++){api.event(events[i]);api.flush();api.test_capture_state();assert.deepEqual(captured,readFileSync(dir+'state'+(i+1)+'.bin'));}
assert.deepEqual([api.read(0),api.read(1),api.read(2)],[1n,101n,22n]);assert.deepEqual(writes,[{id:2,value:'21'},{id:0,value:'1'},{id:1,value:'101'},{id:2,value:'22'}]);
writeFileSync('build/route-layouts-review/wasm-checks.json',JSON.stringify({nativeWasmParity:true,completedResumption:true,onlyChangedBindings:true,fullSuiteRun:false},null,2)+'\n');console.log('PASS route-layout native/Wasm byte parity and targeted writes');
