import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const wasm=readFileSync(new URL('../build/callback-flush/app.wasm',import.meta.url));
const image=readFileSync(new URL('../build/callback-flush/state.bin',import.meta.url));
const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); const writes=[]; const effects=[]; let stdout=''; let schedules=0;
// Native HTML already contains these values; resume does not rewrite them.
const dom=new Map([[0,'0'],[1,'-1'],[2,'old'],[3,'none']]);
const imports={goose:createGooseImports(mem,{writeStdout(b){stdout+=new TextDecoder().decode(b);while(stdout.includes('\n')){const end=stdout.indexOf('\n');const line=stdout.slice(0,end);stdout=stdout.slice(end+1);assert.match(line,/^effect=-?\d+$/);assert.equal(dom.get(1),line.slice('effect='.length),'trigger DOM publishes before its effect');effects.push(line);}},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{
  host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(image.length>destination.len)return 0n;destination.view.set(image);return BigInt(image.length);},
  host_text(id,...a){const text=mem.readSliceUtf8(a).text;dom.set(Number(id),text);writes.push([Number(id),text]);},host_attribute(){},host_class(){},host_property(){},host_remove(){},host_schedule_flush(){schedules++;}
}};
const api=new WebAssembly.Instance(new WebAssembly.Module(wasm),imports).exports; state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);
assert.deepEqual(writes,[],'native state resumes without initial DOM writes');
assert.deepEqual(effects,['effect=-1']);
api.event(0);assert.equal(Number(api.read(0)),2);assert.equal(Number(api.read(1)),2);
assert.equal(dom.get(2),'π 🪿');assert.equal(dom.get(3),'none','receiving assignment stays staged after its scope drains');
assert.deepEqual(writes,[[0,'1'],[0,'2'],[1,'2'],[2,'π 🪿']]);
assert.deepEqual(effects,['effect=-1','effect=2']);assert.equal(schedules,1,'remaining receiver requests one turn');
api.flush();assert.equal(dom.get(3),'old','owned result captures committed text before draining');
assert.deepEqual(writes,[[0,'1'],[0,'2'],[1,'2'],[2,'π 🪿'],[3,'old']]);
const count=writes.length;api.flush();assert.equal(writes.length,count,'empty flush does no DOM work');
console.log('PASS callback flush native-image/Wasm capture, publication order and staged receiver');
