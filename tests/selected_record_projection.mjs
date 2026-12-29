import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root=process.env.GANDR_SELECTED_RECORD_OUT;
const bindingIds=JSON.parse(process.env.GANDR_SELECTED_RECORD_BINDINGS);
const initialValues=JSON.parse(process.env.GANDR_SELECTED_RECORD_INITIAL);
const events=JSON.parse(process.env.GANDR_SELECTED_RECORD_EVENTS);
function boot(frame) {
const state={memory:null,memory64:false,reserve:null};
const mem=createMemoryAccess(state), nodes=new Map(bindingIds.map((id,i)=>[String(id),{textContent:initialValues[i]}]));
let callbacks=0;
const imports={goose:createGooseImports(mem,{writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{
  host_copy_frame_v1(...args){const dst=mem.readSliceView(args);assert(dst.len>=frame.length);dst.view.set(frame);return BigInt(frame.length);},
  host_text(id,...args){callbacks++;nodes.get(String(id)).textContent=mem.readSliceUtf8(args).text;},
  host_attribute(){callbacks++;},host_class(){callbacks++;},host_property(){callbacks++;},host_remove(){callbacks++;},host_schedule_flush(){},
}};
const api=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(`${root}/app.wasm`)),imports).exports;state.memory=api.memory;state.reserve=api['goose.reserve'];
api._start();
return {api,nodes,writes:()=>callbacks};
}
const rejected=boot(readFileSync(`${root}/bad-frame.bin`));
assert.equal(rejected.api.resume(),0);assert.equal(rejected.writes(),0,'invalid selected index frame rejects before host writes');
const app=boot(readFileSync(`${root}/state-0.bin`));
const {api,nodes}=app;
assert.equal(api.resume(),1);assert.equal(app.writes(),0);assert.deepEqual([...nodes.values()].map(n=>n.textContent),initialValues);
const values=()=>[...nodes.values()].map(n=>n.textContent);
api.event(events.callback);api.flush();assert.deepEqual(values(),['Austin','true']);
assert.equal(api.event(events.bad),0n);api.flush();assert.deepEqual(values(),['Austin','true']);
api.event(events.recover);api.flush();assert.deepEqual(values(),['Denver','false']);
api.event(events.select);assert.equal(api.event(events.bad),0n);api.flush();assert.deepEqual(values(),['Austin','true'],'invalid edit preserves earlier queued selection');
assert.notEqual(api.event(events.reverse),0n);api.flush();assert.deepEqual(values(),['Denver','false']);
assert.notEqual(api.event(events.draft),0n);api.flush();assert.deepEqual(values(),['Boulder','false']);
const beforeReplacement=app.writes();assert.notEqual(api.event(events.replace),0n);api.flush();assert.deepEqual(values(),['Boulder','false']);assert.equal(app.writes(),beforeReplacement,'replacement does not emit redundant selected-record writes');
assert.equal(api.event(events.shrink),0n);api.flush();assert.deepEqual(values(),['Boulder','false']);
assert.notEqual(api.event(events.recover),0n);api.flush();assert.deepEqual(values(),['Reno','false']);
api.dispose();const afterDispose=app.writes();assert.equal(api.event(events.select),0n);api.flush();assert.equal(app.writes(),afterDispose,'disposed projection rejects late events');
console.log('PASS selected-record memo real SSR resume, selection, reorder, owner draft, replacement and disposal');
