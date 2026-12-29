import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {dirname, resolve, join} from 'node:path';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const wasmPath = resolve(process.env.DYNAMIC_TASK_CHILDREN_WASM || 'build/dynamic-task-children/dynamic_task_children.wasm');
const state = {memory: null, memory64: false, reserve: null};
const memory = createMemoryAccess(state);
let output = '';
const imports = {goose: createGooseImports(memory, {
  writeStdout(bytes) { output += new TextDecoder().decode(bytes); },
  writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); },
})};
const api = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(wasmPath)), imports).exports;
state.memory = api.memory;
state.reserve = api['goose.reserve'];
api._start();
const warmedBytes = state.memory.buffer.byteLength;
for (let i = 0; i < 10; i++) assert.equal(api.warm_run(), 8n);
for (let i = 0; i < 10; i++) assert.equal(api.warm_nested_run(), 8n);
assert.equal(state.memory.buffer.byteLength, warmedBytes, 'warm ownership runs must not grow Wasm memory');
const nativePath = join(dirname(wasmPath), 'native-output.log');
assert.equal(output, readFileSync(nativePath, 'utf8'), 'Wasm output must exactly match native output');
const lines = output.trim().split('\n');
assert.equal(lines.length, 10, output);
assert.equal(lines[0], 'PASS nested parent retirement cancels descendants and preserves sibling');
assert.equal(lines.at(-1), 'PASS repeated slot reuse and scope disposal reject stale ownership');
console.log('PASS executed Wasm dynamic task-child ownership proof');
