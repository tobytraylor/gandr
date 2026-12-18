import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root=new URL('../',import.meta.url), dir=new URL('build/b220_named_users/',root);
const native=readFileSync(new URL('native-output.txt',dir),'utf8');
assert.match(native,/Ada π/);
assert.match(native,/Ada Lovelace 🪿/);
assert.match(native,/Grace/);
assert.match(native,/Grace &amp; &quot;Hopper&quot;/);
const states=native.trim().split('\n');
assert.equal(states.length,4);
assert(states[0].indexOf('Ada π') < states[0].indexOf('Grace'));
assert(states[1].indexOf('Ada Lovelace 🪿') < states[1].indexOf('Grace'));
assert(states[2].indexOf('Grace') < states[2].indexOf('Ada Lovelace 🪿'));
assert(states[3].indexOf('Ada π') < states[3].indexOf('Grace'));

let output=''; const state={memory:null,memory64:false,reserve:null};
const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(readFileSync(new URL('fixture.wasm',dir)),{goose});
state.memory=instance.exports.memory; state.reserve=instance.exports['goose.reserve']; instance.exports._start();
assert.equal(output,native);
console.log('PASS keyed UTF-8 fields retain equality, reorder identity, escaping and native/Wasm output parity');
