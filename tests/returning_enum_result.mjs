import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = new URL('../', import.meta.url);
const image = readFileSync(new URL('build/returning-enum-result/initial.bin', root));
const events = JSON.parse(readFileSync(new URL('build/returning-enum-result/events.json', root)));
const wasm = readFileSync(new URL('build/returning-enum-result/app.wasm', root));
function run(event) {
    const state = {memory:null, memory64:false, reserve:null}; const writes = [];
    const mem = createMemoryAccess(state);
    const imports = {goose:createGooseImports(mem, {writeStdout(){}, writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}}), env: {
        host_copy_frame_v1(...args) { const destination=mem.readSliceView(args); if(image.length>destination.len)return 0n; destination.view.set(image); return BigInt(image.length); },
        host_text(id, ...args) { writes.push([Number(id), mem.readSliceUtf8(args).text]); },
        host_attribute(){}, host_class(){}, host_property(){}, host_remove(){}, host_schedule_flush(){},
    }};
    const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
    state.memory = api.memory; state.reserve = api['goose.reserve']; api._start(); assert.equal(api.resume(), 1); assert.equal(writes.length, 0);
    writes.length = 0; api.event(event); api.flush(); return {api, writes};
}
const spanish = run(events.spanish); assert.deepEqual(spanish.writes.map(item => item[1]), ['Locale.es']);
const captured = run(events.preferSpanish); assert.deepEqual(captured.writes.map(item => item[1]), ['Locale.es']);
const equal = run(events.english); assert.equal(equal.writes.length, 0);
const beforeDispose = spanish.writes.length; spanish.api.dispose(); spanish.api.event(events.spanish); spanish.api.flush(); assert.equal(spanish.writes.length, beforeDispose);
console.log('PASS actual Wasm imported-enum returning result, resume, dependency, equality and disposal');
