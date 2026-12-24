import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const out = process.env.GANDR_SIGNED_I64_OUT;
assert.ok(out, 'GANDR_SIGNED_I64_OUT is required');
async function runWasm(path) {
  const state = {memory:null, memory64:false, reserve:null};
  let output = '';
  const imports = createGooseImports(createMemoryAccess(state), {
    writeStdout: bytes => { output += new TextDecoder().decode(bytes); },
    writeStderr: bytes => { throw Error(new TextDecoder().decode(bytes)); },
  });
  const {instance} = await WebAssembly.instantiate(readFileSync(path), {goose: imports});
  state.memory = instance.exports.memory;
  state.reserve = instance.exports['goose.reserve'];
  instance.exports._start();
  return output;
}
const defaultNative = readFileSync(`${out}/default/native.txt`, 'utf8');
const asyncNative = readFileSync(`${out}/async/native.txt`, 'utf8');
const loadingNative = readFileSync(`${out}/loading/native.txt`, 'utf8');
assert.equal(await runWasm(`${out}/default/probe.wasm`), defaultNative);
assert.equal(await runWasm(`${out}/async/probe.wasm`), asyncNative);
assert.equal(await runWasm(`${out}/loading/probe.wasm`), loadingNative);
assert.match(defaultNative, /-9223372036854775808/);
assert.equal(asyncNative.trim(), '-9223372036854775808');
console.log('PASS signed i64 native/O2-Wasm execution parity');
