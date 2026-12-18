import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const state = {memory: null, memory64: false, reserve: null};
const memory = createMemoryAccess(state);
let output = '', trace = '';
const goose = createGooseImports(memory, {
  writeStdout: bytes => { output += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw new Error(new TextDecoder().decode(bytes)); },
});
const instance = new WebAssembly.Instance(new WebAssembly.Module(readFileSync('build/automatic-async-let/fixture.wasm')), {
  goose,
  env: {
    gs_os_write_file(...args) {
      const path = memory.readSliceUtf8(args);
      const bytes = memory.readSlice(args, path.next);
      if (path.text === 'build/automatic-async-let/trace.txt') trace = new TextDecoder().decode(bytes.bytes);
      return 1;
    },
  },
});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(output.trim(), '10');
assert.equal(trace, '10,11,');
console.log('PASS native/Wasm automatic-let dispatch order and result agree');
