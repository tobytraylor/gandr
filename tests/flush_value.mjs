import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const wasm = readFileSync(new URL('../build/flush-value/app.wasm', import.meta.url));
const image = readFileSync(new URL('../build/flush-value/state.bin', import.meta.url));
const state = {memory:null,memory64:false,reserve:null};
const mem = createMemoryAccess(state); const writes=[]; const order=[]; let schedules=0; let stdout='';
const dom = new Map([[0,'0'],[1,'-1'],[2,'-1'],[3,'-1'],[4,'old'],[5,'none'],[6,'none'],[7,'false'],[8,'false']]);
const imports={goose:createGooseImports(mem,{writeStdout(bytes){stdout+=new TextDecoder().decode(bytes);while(stdout.includes('\n')){const end=stdout.indexOf('\n');const line=stdout.slice(0,end);stdout=stdout.slice(end+1);assert.match(line,/^effect=-?\d+$/);const value=line.slice('effect='.length);assert.equal(dom.get(3),value,'the effect observes the already-published trigger DOM');order.push('effect:'+line);}},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{
  host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(image.length>destination.len)return 0n;destination.view.set(image);return BigInt(image.length);}, host_text(id,...args){const text=mem.readSliceUtf8(args).text;dom.set(Number(id),text);writes.push(text);order.push('dom');},
  host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){schedules++;}
}};
const api=new WebAssembly.Instance(new WebAssembly.Module(wasm),imports).exports;
state.memory=api.memory; state.reserve=api['goose.reserve']; api._start(); assert.equal(api.resume(),1);
assert.deepEqual(writes,[], 'native image resumes without initial DOM writes');
assert.equal(Number(api.read(0)),0); assert.equal(Number(api.read(1)),-1);
api.event(0); assert.equal(Number(api.read(0)),4); assert.equal(Number(api.read(1)),0); assert.equal(Number(api.read(2)),4); assert.equal(Number(api.read(3)),4); assert.equal(Number(api.read(7)),1); assert.equal(Number(api.read(8)),0);
assert.equal(schedules,0, 'all changed writes drained inside the event, so no redundant host wakeup');
const beforeEmptyFlush=[...writes];
api.flush(); assert.equal(Number(api.read(1)),0); assert.equal(Number(api.read(2)),4); assert.equal(Number(api.read(3)),4);
assert.deepEqual(writes,beforeEmptyFlush,'an empty later flush does no DOM work');
assert.deepEqual(writes,['2','4','0','4','4','queued','π 🪿','old','π 🪿','true']);
assert(order.some(value=>value.startsWith('effect:')));
assert(order.filter(value=>value.startsWith('effect:')).length === 2, 'initial and one committed effect application');
console.log('PASS return-valued flush Wasm capture drains then stages outer assignment');
