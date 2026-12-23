import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';
const dir = new URL('../build/nested-async-records/', import.meta.url);
const state = { memory: null, memory64: false, reserve: null };
let output = '';
const goose = createGooseImports(createMemoryAccess(state), {
  writeStdout(bytes) { output += new TextDecoder().decode(bytes); },
  writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); },
});
const { instance } = await WebAssembly.instantiate(readFileSync(new URL('conformance.wasm', dir)), {
  goose, env: { gs_os_arg_count: () => 0n, gs_os_arg: () => {}, gs_os_write_file: () => 1 },
});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.match(output, /PASS Wasm nested record result matches native schema-ordered JSON/);
console.log('nested async records: actual Wasm execution passed');
