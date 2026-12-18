import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const checks=[];
for(const folder of ['loading','failure_owners/single']){
 const root=new URL('../build/'+folder+'/',import.meta.url),memory={memory:null,memory64:false,reserve:null};let output='';
 const goose=createGooseImports(createMemoryAccess(memory),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
 const instance=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('failure-conformance.wasm',root))),{goose,env:{}});
 memory.memory=instance.exports.memory;memory.reserve=instance.exports['goose.reserve'];instance.exports._start();
 assert.equal(output,readFileSync(new URL('failure-native-output.txt',root),'utf8'));
 const cases=output.split('\n').filter(line=>line.startsWith('PASS ')).length;checks.push({folder,nativeWasmEqual:true,cases});
}
const count=checks.reduce((n,c)=>n+c.cases,0);writeFileSync('build/failure_owners/checks.json',JSON.stringify({checks,cases:count,fullSuiteRun:false},null,2)+'\n');console.log(count,'generated owner failure/retry native/Wasm cases passed');
