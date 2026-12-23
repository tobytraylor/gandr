import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';

const state = { memory: null, memory64: false, reserve: null };
let output = '';
const goose = createGooseImports(createMemoryAccess(state), {
  writeStdout(bytes) { output += new TextDecoder().decode(bytes); },
  writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); },
});
const { instance } = await WebAssembly.instantiate(
  readFileSync(new URL('../build/nested-async-codec/codec.wasm', import.meta.url)),
  { goose, env: { gs_os_arg_count: () => 0n, gs_os_arg: () => {}, gs_os_write_file: () => 1 } },
);
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.match(output, /PASS direct nested codec roundtrip/);
console.log('nested async codec: actual Wasm direct roundtrip passed');
