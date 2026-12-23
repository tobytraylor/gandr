import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createTasks} from '../packages/browser/task-bridge.js';
const app=await createTasks(new WebAssembly.Module(readFileSync('build/async-while-advanced/client.wasm')),{fetch:async url=>new Response(String(url).split('/').at(-1))});
app.begin(3);
for(let i=0;i<600&&app.exports.status()===1;i++) await new Promise(resolve=>setTimeout(resolve,5));
assert.equal(app.exports.status(),2); assert.equal(app.exports.total(),12n); app.dispose();
console.log('PASS async while actual Wasm nested control flow and awaited locals');
