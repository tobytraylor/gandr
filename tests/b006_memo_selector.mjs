import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const dir = process.argv[2] ? pathToFileURL(process.argv[2]+'/') : new URL('../build/b006-memo-selector/', import.meta.url);
const expected = readFileSync(new URL('native-output.txt', dir), 'utf8');
let output = '';
const memory = {memory:null, memory64:false, reserve:null};
const goose = createGooseImports(createMemoryAccess(memory), {
  writeStdout: bytes => { output += new TextDecoder().decode(bytes); },
  writeStderr: bytes => { throw Error(new TextDecoder().decode(bytes)); },
});
const {instance} = await WebAssembly.instantiate(
  readFileSync(new URL('conformance.wasm', dir)),
  {goose, env:{gs_os_arg_count:()=>0n, gs_os_arg:()=>{throw Error('unexpected argument');}, gs_os_write_file:()=>1}},
);
memory.memory = instance.exports.memory;
memory.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert.equal(output, expected);
assert.equal(output.trim().split('\n').length, 5);
console.log('Memo selector actual Wasm execution matches native output');
