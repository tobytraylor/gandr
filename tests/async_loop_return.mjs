import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {returnFromLoop, returnFromEmptyLoop, returnWithUnusedWork, unconditionalLoopReturn, nestedLoopReturn} from '../examples/async/SavedLoop.js';
const out=process.env.GANDR_ASYNC_LOOP_RETURN_OUT;
const state={memory:null,memory64:false,reserve:null}; let output='';
const imports=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
const {instance}=await WebAssembly.instantiate(readFileSync(`${out}/conformance.wasm`),{goose:imports});
state.memory=instance.exports.memory; state.reserve=instance.exports['goose.reserve']; instance.exports._start();
assert.equal(output,readFileSync(`${out}/native.txt`,'utf8'));
const pending=[]; const fetchNumber=id=>new Promise(resolve=>pending.push({id,resolve}));
const early=returnFromLoop(5,fetchNumber); const first=pending.shift(); assert.equal(first.id,5); first.resolve(50); for (let turn=0; turn<4 && pending.length===0; turn++) await Promise.resolve();
assert.equal(pending[0].id,6); pending.shift().resolve(60); assert.equal(await early,60);
assert.equal(await returnFromEmptyLoop(9,fetchNumber),9);
assert.equal(await unconditionalLoopReturn(9),9);
{
  const pending=[], keys=[];
  const result=nestedLoopReturn(5,id=>new Promise(resolve=>{keys.push(id);pending.push(resolve);}));
  for (const value of [50,60]) {
    assert.equal(pending.length,1);
    pending.shift()(value);
    for(let turn=0;turn<4;turn++) await Promise.resolve();
  }
  assert.equal(await result,60);
  assert.deepEqual(keys,[5,6]);
}
{
  const owned=[]; const request=id=>new Promise(resolve=>owned.push({id,resolve}));
  const result=returnWithUnusedWork(5,request); assert.equal(owned[0].id,5); owned.shift().resolve(50); for(let turn=0;turn<4&&owned.length===0;turn++) await Promise.resolve();
  assert.equal(owned[0].id,6); let settled=false; result.then(()=>{settled=true;}); await Promise.resolve(); assert.equal(settled,false); owned.shift().resolve(60); assert.equal(await result,5); assert.equal(settled,true);
}
{
  const owned=[];
  const result=returnWithUnusedWork(5,id=>new Promise((resolve,reject)=>owned.push({id,resolve,reject})));
  owned.shift().resolve(50);
  for(let turn=0;turn<4&&owned.length===0;turn++) await Promise.resolve();
  assert.equal(owned[0].id,6);
  const rejection=assert.rejects(result,/owned failure/);
  owned.shift().reject(new Error('owned failure'));
  await rejection;
  assert.equal(owned.length,0);
}
console.log('PASS saved async loop return actual Wasm and JavaScript');
