import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const dir = new URL('../build/failure_scopes/', import.meta.url);
const memory = {memory:null,memory64:false,reserve:null};
let output = '';
const goose = createGooseImports(createMemoryAccess(memory), {
  writeStdout: bytes => { output += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw Error(new TextDecoder().decode(bytes)); },
});
const module = new WebAssembly.Module(readFileSync(new URL('conformance.wasm', dir)));
const instance = new WebAssembly.Instance(module, {goose,env:{}});
memory.memory = instance.exports.memory;
memory.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(output, readFileSync(new URL('native-output.txt', dir), 'utf8'));
assert.match(output, /safe public projection/);
assert.match(output, /reset pending/);
const cases = output.split('\n').filter(line => line.startsWith('PASS ')).length;
assert.ok(cases >= 16, `expected at least 16 distinct PASS-labelled cases, got ${cases}`);
writeFileSync(new URL('wasm-output.txt', dir), output);
writeFileSync(new URL('checks.json', dir), JSON.stringify({
  cases, nativeWasmEqual: true, fullSuiteRun: false,
}, null, 2) + '\n');
console.log(cases,'B052 owned-failure Wasm/native parity cases passed');
