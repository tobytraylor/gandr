import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root=process.env.GANDR_SELECTED_RECORD_OUT;
const bindingIds=JSON.parse(process.env.GANDR_SELECTED_RECORD_BINDINGS);
const initialValues=JSON.parse(process.env.GANDR_SELECTED_RECORD_INITIAL);
const events=JSON.parse(process.env.GANDR_SELECTED_RECORD_EVENTS);
const frame=readFileSync(`${root}/state-0.bin`), state={memory:null,memory64:false,reserve:null};
const mem=createMemoryAccess(state), nodes=new Map(bindingIds.map((id,i)=>[String(id),{textContent:initialValues[i]}]));
let callbacks=0;
const imports={goose:createGooseImports(mem,{writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{
  host_copy_frame_v1(...args){const dst=mem.readSliceView(args);assert(dst.len>=frame.length);dst.view.set(frame);return BigInt(frame.length);},
  host_text(id,...args){callbacks++;nodes.get(String(id)).textContent=mem.readSliceUtf8(args).text;},
  host_attribute(){callbacks++;},host_class(){callbacks++;},host_property(){callbacks++;},host_remove(){callbacks++;},host_schedule_flush(){},
}};
const api=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(`${root}/app.wasm`)),imports).exports;state.memory=api.memory;state.reserve=api['goose.reserve'];
api._start();assert.equal(api.resume(),1);assert.equal(callbacks,0);assert.deepEqual([...nodes.values()].map(n=>n.textContent),initialValues);
const values=()=>[...nodes.values()].map(n=>n.textContent);
assert.notEqual(api.event(events.select),0n);api.flush();assert.deepEqual(values(),['Austin','true']);
assert.notEqual(api.event(events.reverse),0n);api.flush();assert.deepEqual(values(),['Denver','false']);
assert.notEqual(api.event(events.draft),0n);api.flush();assert.deepEqual(values(),['Boulder','false']);
const beforeReplacement=callbacks;assert.notEqual(api.event(events.replace),0n);api.flush();assert.deepEqual(values(),['Boulder','false']);assert.equal(callbacks,beforeReplacement,'replacement does not emit redundant selected-record writes');
api.dispose();const afterDispose=callbacks;assert.equal(api.event(events.select),0n);api.flush();assert.equal(callbacks,afterDispose,'disposed projection rejects late events');
console.log('PASS selected-record memo real SSR resume, selection, reorder, owner draft, replacement and disposal');
