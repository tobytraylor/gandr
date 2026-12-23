import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';

const root = path.dirname(fileURLToPath(import.meta.url));
const wasm = readFileSync(path.join(root, '../build/task-admission-bounds/conformance.wasm'));
let output = '';
const memory = { memory: null, memory64: false, reserve: null };
const imports = createGooseImports(createMemoryAccess(memory), {
  writeStdout(bytes) { output += new TextDecoder().decode(bytes); },
  writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); },
});
const { instance } = await WebAssembly.instantiate(wasm, { goose: imports });
memory.memory = instance.exports.memory;
memory.reserve = instance.exports['goose.reserve'];
instance.exports._start();
const expected = [
  'PASS 31-level acyclic join chain settles in order',
  'PASS reverse-slot 31-level join chain propagates at full depth',
  'PASS task admission capacity is structured and disposal cleans work',
  'PASS stale generations, foreign owners and unrelated progress are isolated',
].join('\n') + '\n';
assert.equal(output, expected);
console.log('PASS task admission bounds native/Wasm output matches');
