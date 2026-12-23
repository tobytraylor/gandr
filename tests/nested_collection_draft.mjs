import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = new URL('../', import.meta.url);
const wasm = readFileSync(new URL('build/b009-nested-collection-draft/app.wasm', root));
const memoryState = {memory: null, memory64: false, reserve: null};
const mem = createMemoryAccess(memoryState);
const output = [];
const imports = {
  goose: createGooseImports(mem, {writeStdout() {}, writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); }}),
  env: {
    host_text(_id, ...args) { output.push(mem.readSliceUtf8(args).text); },
    host_attribute() {}, host_class() {}, host_property() {}, host_remove() {},
    host_schedule_flush() {}, host_copy_frame_v1() { return 0n; },
  },
};
const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
memoryState.memory = api.memory;
memoryState.reserve = api['goose.reserve'];
api._start();
api.test_seed();

assert.equal(api.event(0), 2n);
assert.equal(api.flush(), 2n);
assert.deepEqual(output, ['Boulder', 'true']);
console.log('PASS Wasm nested collection draft updates publish nested leaves');
