import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root = new URL('../', import.meta.url);
const bytes=Buffer.from(readFileSync(new URL('build/keyed-context-callbacks/initial.b64',root),'utf8').trim(),'base64');
const events=JSON.parse(readFileSync(new URL('build/keyed-context-callbacks/events.json',root))); const wasm=readFileSync(new URL('build/keyed-context-callbacks/app.wasm',root));
function run(eventIds){const s={memory:null,memory64:false,reserve:null};const mem=createMemoryAccess(s);const trace=[];const imports={goose:createGooseImports(mem,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(bytes.length>destination.len)return 0n;destination.view.set(bytes);return BigInt(bytes.length);},host_text(){},host_attribute(){},host_class(){},host_property(){},host_remove(){},host_row_remove(){},host_row_place(){},host_schedule_flush(){}}};const api=new WebAssembly.Instance(new WebAssembly.Module(wasm),imports).exports;s.memory=api.memory;s.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);assert.equal(Number(api.read(0)),0);for(const id of eventIds){api.event_scoped(id,BigInt(1));api.flush();}return api;}
assert.equal(Number(run([events.inherited]).read(0)),10,'inherited callback resolves nearest row callback prop');
assert.equal(Number(run([events.local_inherited]).read(3)),1,'inherited row-local callback updates its owner');
assert.equal(Number(run([events.local_inherited,events.reverse,events.local_inherited]).read(3)),2,'inherited row-local callback keeps its owner after reorder');
assert.equal(Number(run([events.local]).read(3)),1,'row-local callback remains local');
const reordered=run([events.local,events.reverse]);assert.equal(Number(reordered.read(3)),1,'row state survives keyed reorder');
assert.deepEqual([Number(reordered.group_key(0,BigInt(0))),Number(reordered.group_key(0,BigInt(1)))],[2,1],'Wasm reports reversed key order');
const retired=run([events.local_second,events.inherited_second,events.local_inherited_second,events.reverse,events.remove]);const totalBefore=Number(retired.read(0));const localBefore=Number(retired.read(5));retired.event_scoped(events.local_second,BigInt(1));retired.flush();retired.event_scoped(events.inherited_second,BigInt(1));retired.flush();retired.event_scoped(events.local_inherited_second,BigInt(1));retired.flush();assert.equal(Number(retired.read(0)),totalBefore,'retired inherited event cannot update parent');assert.equal(Number(retired.read(5)),localBefore,'retired local events cannot update row state');
console.log('PASS actual Wasm keyed inherited callback context');
