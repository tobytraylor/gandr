import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = new URL('../', import.meta.url);
const wasm = readFileSync(new URL('build/b345-conditional-string-mask/app.wasm', root));
const memoryState = {memory: null, memory64: false, reserve: null};
const mem = createMemoryAccess(memoryState);
const output = [];
const imports = {
  goose: createGooseImports(mem, {
    writeStdout() {},
    writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); },
  }),
  env: {
    host_text(_id, ...args) { output.push(mem.readSliceUtf8(args).text); },
    host_attribute() {}, host_class() {}, host_property() {}, host_remove() {},
    host_schedule_flush() {},
    host_copy_frame_v1() { return 0n; },
  },
};
const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
memoryState.memory = api.memory;
memoryState.reserve = api['goose.reserve'];
api._start();
api.test_seed();

// Event 1 edits the inactive middle branch while useLeft/useInner select left.
// It must not emit a selected-value update. Switching inner selects middle and
// emits its current value; editing it then emits the new selected text.
assert.equal(api.event(1), 8n);
assert.equal(api.flush(), 8n);
assert.deepEqual(output, []);
output.length = 0;
api.test_seed();
assert.equal(api.event(3), 2n);
assert.equal(api.flush(), 34n);
assert.deepEqual(output, ['middle']);
assert.equal(api.event(1), 8n);
assert.equal(api.flush(), 40n);
assert.deepEqual(output, ['middle', 'middle!']);

// The same client then checks the outer branch: switching to right and
// editing right both update the selected text through the nested mask.
output.length = 0;
assert.equal(api.event(4), 1n);
assert.equal(api.flush(), 33n);
assert.equal(api.event(2), 16n);
assert.equal(api.flush(), 48n);
assert.deepEqual(output, ['right', 'right!']);
console.log('PASS Wasm nested owned-text branch updates preserve active mask');
