import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import path from 'node:path';
import {pathToFileURL} from 'node:url';
const [sdk, out] = process.argv.slice(2);
assert(sdk && out);
const runtime = pathToFileURL(path.join(sdk, 'framework/packages/browser/vendor/runtime.js'));
const memory = pathToFileURL(path.join(sdk, 'framework/packages/browser/vendor/memory.js'));
const {createGooseImports} = await import(runtime);
const {createMemoryAccess} = await import(memory);
const state = {memory:null, memory64:false, reserve:null};
let output = '';
const imports = createGooseImports(createMemoryAccess(state), {
  writeStdout: bytes => output += new TextDecoder().decode(bytes),
  writeStderr: bytes => {throw Error(new TextDecoder().decode(bytes));},
});
const {instance} = await WebAssembly.instantiate(readFileSync(path.join(out, 'probe.wasm')), {goose:imports});
state.memory = instance.exports.memory;
state.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(output, readFileSync(path.join(out, 'native-output.txt'), 'utf8'));
assert.match(output, /^PASS release /);
console.log('PASS canonical source with SDK native/executed O2 Wasm exact parity');
