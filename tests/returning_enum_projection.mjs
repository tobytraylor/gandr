import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = new URL('../', import.meta.url);
const image = readFileSync(new URL('build/returning-enum-projection/initial.bin', root));
const events = JSON.parse(readFileSync(new URL('build/returning-enum-projection/events.json', root)));
const wasm = readFileSync(new URL('build/returning-enum-projection/app.wasm', root));

function run(event) {
    const state = {memory:null, memory64:false, reserve:null};
    const mem = createMemoryAccess(state);
    const writes = [];
    const imports = {goose:createGooseImports(mem, {writeStdout(){}, writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));}}), env: {
        host_copy_frame_v1(...args) { const destination=mem.readSliceView(args); if(image.length>destination.len)return 0n; destination.view.set(image); return BigInt(image.length); },
        host_text(id, ...args) { writes.push([Number(id), mem.readSliceUtf8(args).text]); },
        host_attribute(){}, host_class(){}, host_property(){}, host_remove(){}, host_schedule_flush(){},
    }};
    const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
    state.memory = api.memory; state.reserve = api['goose.reserve']; api._start();
    assert.equal(api.resume(), 1);
    assert.equal(writes.length, 0, 'resume must not emit initial text writes');
    writes.length = 0;
    api.event(event); api.flush();
    return {api, writes};
}

const spanish = run(events.spanish);
assert.deepEqual(spanish.writes.map(item => item[1]), ['12']);
const offset = run(events.offset);
assert.deepEqual(offset.writes.map(item => item[1]), ['11']);
const equal = run(events.english);
assert.equal(equal.writes.length, 0, 'equal enum assignment must suppress the projection');
const disposed = spanish.writes.length;
spanish.api.dispose(); spanish.api.event(events.spanish); spanish.api.flush();
assert.equal(spanish.writes.length, disposed, 'disposed projection must remain inert');
console.log('PASS actual Wasm enum returning projection, captured dependency, equality suppression and disposal');
